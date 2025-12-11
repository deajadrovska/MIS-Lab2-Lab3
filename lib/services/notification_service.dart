import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'dart:math';
import 'api_service.dart';
import '../models/meal.dart';
import '../models/category.dart';

// Background message handler (MUST be top-level function)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Background message received: ${message.messageId}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
  FlutterLocalNotificationsPlugin();
  final ApiService _apiService = ApiService();

  bool _initialized = false;
  String? _fcmToken;

  String? get fcmToken => _fcmToken;

  // Initialize notifications
  Future<void> initialize() async {
    if (_initialized) return;

    // Initialize timezone
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Skopje'));

    // Request permission
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('✅ Notification permission granted');
    } else {
      print('❌ Notification permission denied');
      return;
    }

    // Set up background message handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Initialize local notifications
    const AndroidInitializationSettings androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Create notification channel
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'daily_recipe_channel',
      'Daily Recipe Notifications',
      description: 'Notifications for daily random recipes',
      importance: Importance.high,
    );

    // Get the Android plugin
    var androidPlugin = _localNotifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

// Create the channel
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(channel);
    }


    // Listen to foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Get FCM token
    _fcmToken = await _messaging.getToken();
    print('📱 FCM Token: $_fcmToken');

    // Listen to token refresh
    _messaging.onTokenRefresh.listen((newToken) {
      _fcmToken = newToken;
      print('🔄 FCM Token refreshed: $newToken');
    });

    _initialized = true;
  }

  // Handle notification tap
  void _onNotificationTapped(NotificationResponse response) {
    print('Notification tapped: ${response.payload}');
    // TODO: Navigate to recipe details screen
  }

  // Handle foreground messages
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    print('Foreground message received: ${message.notification?.title}');

    // Show local notification
    await _localNotifications.show(
      message.hashCode,
      message.notification?.title,
      message.notification?.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_recipe_channel',
          'Daily Recipe Notifications',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  // Schedule daily notification at specific time
  Future<void> scheduleDailyRecipeNotification({
    required int hour,
    required int minute,
  }) async {
    await _localNotifications.cancelAll(); // Cancel previous

    // Calculate next notification time
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    // If time has passed today, schedule for tomorrow
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    print('📅 Scheduling daily notification for: $scheduledDate');

    // Get random recipe for notification
    final meal = await _getRandomRecipe();

    await _localNotifications.zonedSchedule(
      0, // notification id
      '🍽️ Recipe of the Day!',
      meal != null
          ? 'Try ${meal.strMeal} today!'
          : 'Discover a delicious recipe today!',
      scheduledDate,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_recipe_channel',
          'Daily Recipe Notifications',
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(''),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
      UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, // Repeat daily
    );

    print('✅ Daily notification scheduled!');
  }

  // Get random recipe from API
  Future<Meal?> _getRandomRecipe() async {
    try {
      // Get all categories
      final List<Category> categories = await _apiService.getCategories();
      if (categories.isEmpty) return null;

      // Pick random category
      final randomCategory = categories[Random().nextInt(categories.length)];

      // Get meals from that category
      final List<Meal> meals = await _apiService.getMealsByCategory(
        randomCategory.strCategory,
      );

      if (meals.isEmpty) return null;

      // Pick random meal
      return meals[Random().nextInt(meals.length)];
    } catch (e) {
      print('Error fetching random recipe: $e');
      return null;
    }
  }

  // Send immediate test notification
  Future<void> sendTestNotification() async {
    final meal = await _getRandomRecipe();

    await _localNotifications.show(
      999,
      '🍽️ Test Notification',
      meal != null
          ? 'Random Recipe: ${meal.strMeal}'
          : 'This is a test notification!',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_recipe_channel',
          'Daily Recipe Notifications',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  // Cancel all notifications
  Future<void> cancelAllNotifications() async {
    await _localNotifications.cancelAll();
    print('🚫 All notifications cancelled');
  }
}