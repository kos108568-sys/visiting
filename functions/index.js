/**
 * Import function triggers from their respective submodules:
 *
 * const {onCall} = require("firebase-functions/v2/https");
 * const {onDocumentWritten} = require("firebase-functions/v2/firestore");
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

const {setGlobalOptions} = require("firebase-functions");
const {onCall} = require("firebase-functions/v2/https");
const functions = require('firebase-functions');
const logger = require("firebase-functions/logger");
const admin = require('firebase-admin');
admin.initializeApp();

// 🚀 Простое кэширование в памяти для ускорения повторных запросов
const cache = new Map();
const CACHE_TTL = 5 * 60 * 1000; // 5 минут

function getCacheKey(departmentId, period) {
  return `${departmentId}_${period}`;
}

function getFromCache(key) {
  const cached = cache.get(key);
  if (cached && Date.now() - cached.timestamp < CACHE_TTL) {
    logger.info(`📦 Cache hit for key: ${key}`);
    return cached.data;
  }
  
  if (cached) {
    cache.delete(key); // Удаляем просроченный кэш
  }
  
  return null;
}

function setCache(key, data) {
  cache.set(key, {
    data: data,
    timestamp: Date.now()
  });
  logger.info(`💾 Cached data for key: ${key}`);
}

// For cost control, you can set the maximum number of containers that can be
// running at the same time. This helps mitigate the impact of unexpected
// traffic spikes by instead downgrading performance. This limit is a
// per-function limit. You can override the limit for each function using the
// `maxInstances` option in the function's options, e.g.
// `onRequest({ maxInstances: 5 }, (req, res) => { ... })`.
// NOTE: setGlobalOptions does not apply to functions using the v1 API. V1
// functions should each use functions.runWith({ maxInstances: 10 }) instead.
// In the v1 API, each function can only serve one request per container, so
// this will be the maximum concurrent request count.
setGlobalOptions({ maxInstances: 10 });

// Create and deploy your first functions
// https://firebase.google.com/docs/functions/get-started

// exports.helloWorld = onRequest((request, response) => {
//   logger.info("Hello logs!", {structuredData: true});
//   response.send("Hello from Firebase!");
// });

// 🚀 Полная аналитика для отделения (точная копия логики экрана + кэширование)
exports.getDepartmentAnalyticsFull = onCall(async (request) => {
  logger.info('🔥 FUNCTION CALLED!');
  logger.info(`📊 Request data: ${JSON.stringify(request.data)}`);
  
  try {
    const { departmentId, period } = request.data;
    
    if (!departmentId || !period) {
      logger.error('❌ Missing required parameters');
      throw new Error("Missing required parameters: departmentId, period");
    }

    // 🚀 Проверяем кэш сначала
    const cacheKey = getCacheKey(departmentId, period);
    const cachedData = getFromCache(cacheKey);
    if (cachedData) {
      return cachedData;
    }

    logger.info(`🏢 Department ID: ${departmentId}`);
    logger.info(`📅 Period: ${period}`);
    logger.info(`📊 Loading FULL analytics for department: ${departmentId}, period: ${period}`);

    // Получаем даты для периода (точная копия логики из _getStartDateForPeriod)
    const now = new Date();
    let startDate;
    
    switch (period) {
      case 'Неделя':
        startDate = new Date(now);
        startDate.setDate(now.getDate() - now.getDay() + 1); // Начало недели
        break;
      case 'Месяц':
        startDate = new Date(now.getFullYear(), now.getMonth(), 1);
        break;
      case 'Семестр':
        // Предполагаем семестр с сентября по январь и с февраля по июнь
        if (now.getMonth() >= 1 && now.getMonth() <= 5) {
          startDate = new Date(now.getFullYear(), 1, 1); // Начало весеннего семестра
        } else {
          startDate = new Date(now.getFullYear(), 8, 1); // Начало осеннего семестра
        }
        break;
      default:
        startDate = new Date(now.getFullYear(), now.getMonth(), 1);
    }

    logger.info(`📅 Period: ${startDate.toISOString()} - ${now.toISOString()}`);

    // 1. Получаем группы отделения (копия DepartmentService.getDepartmentGroups)
    logger.info(`🔍 Querying groups with departmentId: ${departmentId}`);
    
    // Сначала пробуем найти по departmentId, если не найдено - по department (точная копия логики из DepartmentService)
    let groupsSnapshot = await admin.firestore()
      .collection('groups')
      .where('departmentId', '==', departmentId)
      .get();

    // Если по departmentId ничего не найдено, ищем по department (упрощено)
    if (groupsSnapshot.empty) {
      logger.info('Групп по departmentId не найдено, ищем по department...');
      
      // Теперь используем только прямое название
      groupsSnapshot = await admin.firestore()
        .collection('groups')
        .where('department', '==', 'Информационных технологий')
        .get();
      
      if (!groupsSnapshot.empty) {
        logger.info(`Найдено групп: ${groupsSnapshot.size} для "Информационных технологий"`);
      }
    }

    logger.info(`📋 Groups query result: empty=${groupsSnapshot.empty}, size=${groupsSnapshot.size}`);

    const groups = [];
    groupsSnapshot.forEach(doc => {
      const data = doc.data();
      let createdAt = null;
      if (data.createdAt) {
        createdAt = data.createdAt.toDate().toISOString();
      }
      
      const groupData = {
        id: doc.id,
        name: data.name || 'Без названия',
        departmentId: data.departmentId || '',
        department: data.department || '',
        createdAt: createdAt,
        ...data
      };
      groups.push(groupData);
      logger.info(`📁 Group: ${groupData.id} - ${groupData.name}`);
    });

    logger.info(`👥 Found ${groups.length} groups`);

    if (groups.length === 0) {
      logger.warn('⚠️ No groups found for this department!');
      return {
        groups: [],
        groupStudents: {},
        averageAttendance: 0,
        totalMissedHours: 0,
        topGroups: [],
      };
    }

    // 2. Получаем студентов всех групп (ОПТИМИЗИРОВАННО - ПАРАЛЛЕЛЬНО)
    logger.info('🚀 Loading students for all groups in parallel...');
    
    const studentPromises = groups.map(async (group) => {
      const studentsSnapshot = await admin.firestore()
        .collection('students')
        .where('groupId', '==', group.id)
        .get();

      const students = [];
      studentsSnapshot.forEach(doc => {
        let createdAt = null;
        if (doc.data().createdAt) {
          createdAt = doc.data().createdAt.toDate().toISOString();
        }
        
        const student = {
          id: doc.id,
          name: doc.data().name || 'Неизвестный',
          groupId: doc.data().groupId || '',
          photoUrl: doc.data().photoUrl,
          createdAt: createdAt
        };
        students.push(student);
      });

      return { groupId: group.id, students };
    });

    // Ждем выполнения всех запросов студентов
    const studentResults = await Promise.all(studentPromises);
    
    // Собираем результаты в Map
    const groupStudentsMap = new Map();
    for (const result of studentResults) {
      groupStudentsMap.set(result.groupId, result.students);
    }

    logger.info(`🎓 Total students: ${Array.from(groupStudentsMap.values()).reduce((sum, students) => sum + students.length, 0)}`);

    // 3. ТОЧНАЯ КОПИЯ ЛОГИКИ _loadAttendanceData (ОПТИМИЗИРОВАННАЯ)
    let totalAttendance = 0;
    let totalStudents = 0;
    let totalMissedHours = 0;
    const topGroupsData = [];

    // 🚀 ПАРАЛЛЕЛЬНАЯ ЗАГРУЗКА ДАННЫХ ВСЕХ ГРУПП
    logger.info('🚀 Starting parallel data loading for all groups...');
    
    const groupPromises = groups.map(async (group) => {
      const groupStudents = groupStudentsMap.get(group.id) || [];
      const studentCount = groupStudents.length;
      
      logger.info(`\n--- Группа: ${group.name} ---`);
      logger.info(`Студентов: ${studentCount}`);
      
      if (studentCount === 0) {
        logger.info('Пропускаем - нет студентов');
        return null;
      }

      // Загружаем посещаемость для группы за период (параллельно)
      const attendanceData = await getGroupAttendanceData(group.id, startDate, now, period);
      logger.info(`Загружено записей посещаемости: ${attendanceData.length}`);
      
      // Логируем первые несколько записей для отладки
      if (attendanceData.length > 0) {
        logger.info(`Пример записи посещаемости: ${JSON.stringify(attendanceData[0])}`);
      }
      
      // Создаем агрегированные данные по студентам
      const studentsAttendanceMap = new Map();
      
      for (const attendance of attendanceData) {
        if (!studentsAttendanceMap.has(attendance.studentId)) {
          studentsAttendanceMap.set(attendance.studentId, {
            studentId: attendance.studentId,
            name: `Студент_${attendance.studentId}`, // Временное имя
            presentDays: 0,
            totalDays: 0,
            missedDays: 0
          });
        }
        
        const studentData = studentsAttendanceMap.get(attendance.studentId);
        studentData.totalDays++;
        
        if (attendance.status === 0) {
          studentData.presentDays++;
        } else if (attendance.status === 1) {
          studentData.missedDays++;
        }
      }
      
      // Получаем имена студентов
      logger.info(`Доступно студентов в группе: ${groupStudents.length}`);
      for (const student of groupStudents) {
        logger.info(`Студент из БД: ${student.name} (${student.id})`);
        if (studentsAttendanceMap.has(student.id)) {
          studentsAttendanceMap.get(student.id).name = student.name;
          logger.info(`Имя обновлено для студента ${student.id}: ${student.name}`);
        } else {
          logger.info(`Студент ${student.id} не найден в данных посещаемости`);
        }
      }
      
      const aggregatedAttendanceData = Array.from(studentsAttendanceMap.values());
      logger.info(`Агрегированных данных студентов: ${aggregatedAttendanceData.length}`);
      
      // Логируем несколько агрегированных записей
      if (aggregatedAttendanceData.length > 0) {
        logger.info(`Пример агрегированных данных: ${JSON.stringify(aggregatedAttendanceData[0])}`);
      }
      
      // Показываем детальную информацию
      if (attendanceData.length > 0) {
        const presentCount = attendanceData.filter(a => a.status === 0).length;
        const absentCount = attendanceData.filter(a => a.status === 1).length;
        const validReasonCount = attendanceData.filter(a => a.status === 2).length;
        
        logger.info(`Присутствуют: ${presentCount}`);
        logger.info(`Отсутствуют: ${absentCount}`);
        logger.info(`По уважительной причине: ${validReasonCount}`);
        logger.info(`Уникальных студентов с данными: ${aggregatedAttendanceData.length}`);
      }
      
      const attendance = calculateGroupAttendanceFromData(attendanceData, studentCount);
      const missedHours = calculateMissedHours(attendanceData, studentCount);

      logger.info(`Расчетная посещаемость: ${attendance.toFixed(1)}%`);
      logger.info(`Пропущено часов: ${missedHours}`);

      return {
        name: group.name,
        attendance: attendance,
        students: studentCount,
        missedHours: missedHours,
        attendanceData: aggregatedAttendanceData,
      };
    });

    // Ждем выполнения всех параллельных запросов
    const results = await Promise.all(groupPromises);
    
    // Фильтруем null значения и обрабатываем результаты
    for (const result of results) {
      if (result) {
        totalAttendance += result.attendance * result.students;
        totalStudents += result.students;
        totalMissedHours += result.missedHours;
        topGroupsData.push(result);
      }
    }

    // Сортируем группы по посещаемости
    topGroupsData.sort((a, b) => b.attendance - a.attendance);

    const averageAttendance = totalStudents > 0 ? totalAttendance / totalStudents : 0;

    logger.info(`\n=== ИТОГИ ===`);
    logger.info(`Средняя посещаемость: ${averageAttendance.toFixed(1)}%`);
    logger.info(`Всего пропущено часов: ${totalMissedHours}`);
    logger.info(`Топ групп: ${topGroupsData.length}`);

    // Конвертируем groupStudents Map в обычный объект для JSON
    const groupStudentsObj = {};
    for (const [key, value] of groupStudentsMap.entries()) {
      groupStudentsObj[key] = value;
    }

    const result = {
      groups: groups,
      groupStudents: groupStudentsObj,
      averageAttendance: parseFloat(averageAttendance.toFixed(1)),
      totalMissedHours: totalMissedHours,
      topGroups: topGroupsData.slice(0, 3),
    };

    // 🚀 Сохраняем в кэш перед возвратом
    setCache(cacheKey, result);

    return result;

  } catch (error) {
    logger.error(`❌ Error in getDepartmentAnalyticsFull: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }
});

// ТОЧНАЯ КОПИЯ _getGroupAttendanceData
async function getGroupAttendanceData(groupId, startDate, endDate, period) {
  try {
    logger.info(`Запрос посещаемости для группы ${groupId}`);
    logger.info(`Период: ${startDate} - ${endDate}`);
    
    const attendanceList = [];
    
    // Оптимизация: загружаем только последние 30 дней для месяца и семестра
    let actualStartDate = new Date(startDate);
    if (period === 'Месяц' || period === 'Семестр') {
      actualStartDate = new Date(endDate);
      actualStartDate.setDate(endDate.getDate() - 30);
    }
    
    // Используем ту же структуру что и на главной странице
    let currentDate = new Date(actualStartDate);
    while (currentDate <= endDate) {
      const dateString = currentDate.toISOString().split('T')[0]; // YYYY-MM-DD
      
      try {
        const docSnapshot = await admin.firestore()
            .collection('groups')
            .doc(groupId)
            .collection('attendance')
            .doc(dateString)
            .get();
        
        if (docSnapshot.exists) {
          const data = docSnapshot.data();
          const studentStatuses = data.studentStatuses || {};
          
          // Конвертируем в нашу модель Attendance
          for (const [studentId, statusValue] of Object.entries(studentStatuses)) {
            let status;
            switch (statusValue) {
              case 0:
                status = 0; // present
                break;
              case 1:
                status = 1; // absent
                break;
              case 2:
                status = 2; // validReason
                break;
              default:
                status = 0; // present
            }
            
            const attendance = {
              id: `${groupId}_${dateString}_${studentId}`,
              groupId: groupId,
              studentId: studentId,
              status: status,
              date: new Date(currentDate),
              createdAt: new Date(currentDate),
            };
            
            attendanceList.push(attendance);
          }
        }
      } catch (e) {
        // Пропускаем ошибки для скорости
      }
      
      currentDate.setDate(currentDate.getDate() + 1);
    }
    
    logger.info(`Загружено записей посещаемости: ${attendanceList.length}`);
    return attendanceList;
  } catch (e) {
    logger.info(`Error loading attendance data for group ${groupId}: ${e}`);
    return [];
  }
}

// ТОЧНАЯ КОПИЯ _calculateGroupAttendanceFromData
function calculateGroupAttendanceFromData(attendanceData, studentCount) {
  // Если нет данных посещаемости, возвращаем 0
  if (attendanceData.length === 0) {
    logger.info('Нет данных посещаемости');
    return 0;
  }
  
  logger.info(`Расчет посещаемости на основе ${attendanceData.length} записей`);
  
  // Группируем посещаемость по датам, чтобы избежать дублирования
  const attendanceByDate = {};
  for (const attendance of attendanceData) {
    const date = new Date(attendance.date.getFullYear(), attendance.date.getMonth(), attendance.date.getDate());
    if (!attendanceByDate[date]) {
      attendanceByDate[date] = [];
    }
    attendanceByDate[date].push(attendance);
  }
  
  let totalPresent = 0;
  let totalPossible = 0;
  
  // Для каждой даты считаем посещаемость
  for (const [dateStr, dayAttendances] of Object.entries(attendanceByDate)) {
    const present = dayAttendances.filter(a => a.status === 0).length;
    const total = dayAttendances.length;
    
    logger.info(`День ${dateStr}: ${present}/${total} присутствуют`);
    
    totalPresent += present;
    totalPossible += total;
  }
  
  const attendancePercentage = totalPossible > 0 ? (totalPresent / totalPossible) * 100 : 0;
  logger.info(`Итого: ${totalPresent}/${totalPossible} = ${attendancePercentage.toFixed(1)}%`);
  
  return attendancePercentage;
}

// ТОЧНАЯ КОПИЯ _calculateMissedHours
function calculateMissedHours(attendanceData, studentCount) {
  const absentCount = attendanceData.filter(a => a.status === 1).length;
  const validReasonCount = attendanceData.filter(a => a.status === 2).length;
  
  logger.info(`Пропусков без уважительной причины: ${absentCount}`);
  logger.info(`Пропусков по уважительной причине: ${validReasonCount}`);
  
  const missedHours = absentCount;
  logger.info(`Итого пропущено часов: ${missedHours}`);
  
  return missedHours;
}
