import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:roads/firebase_service.dart';
import 'package:roads/l10n/app_localizations.dart';
import 'package:roads/main.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart' as perm;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:collection/collection.dart';
// Backend logic

// String userName = getNameFromEmailInFirestore() as String;

class MapPage extends StatefulWidget {
  final void Function(Locale) setLocale;
  final void Function(ThemeMode) setThemeMode;
  final ThemeMode themeMode;
  const MapPage({
    super.key,
    required this.setLocale,
    required this.setThemeMode,
    required this.themeMode,
  });

  @override
  State<MapPage> createState() => _MapPageState();
}

String? userName;
String? globalPendingNotificationPayload;
bool globalHasHandledInitialNotification = false;

class NotificationData {
  final IconData icon;
  final Color color;
  final String text;
  final LocationMarker? marker;
  NotificationData({
    required this.icon,
    required this.color,
    required this.text,
    this.marker,
  });
}

class SheetHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  @override
  final double minExtent;
  @override
  final double maxExtent;

  SheetHeaderDelegate({
    required this.child,
    required this.minExtent,
    required this.maxExtent,
  });

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox(
      height: maxExtent,
      child: Material(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        color: Theme.of(context).canvasColor,
        child: child,
      ),
    );
  }

  @override
  bool shouldRebuild(SheetHeaderDelegate oldDelegate) {
    return oldDelegate.child != child ||
        oldDelegate.minExtent != minExtent ||
        oldDelegate.maxExtent != maxExtent;
  }
}

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

LocationMarker? selectedMarker;

enum CheckpointStatus { open, traffic, closed }

String getStatusText(BuildContext context, CheckpointStatus status) {
  switch (status) {
    case CheckpointStatus.open:
      return "${AppLocalizations.of(context)!.open} 🟢";
    case CheckpointStatus.traffic:
      return "${AppLocalizations.of(context)!.traffic} 🟠";
    case CheckpointStatus.closed:
      return "${AppLocalizations.of(context)!.closed} 🔴";
  }
}

Color getStatusColor(CheckpointStatus status) {
  switch (status) {
    case CheckpointStatus.open:
      return Colors.green;
    case CheckpointStatus.traffic:
      return Colors.orange;
    case CheckpointStatus.closed:
      return Colors.red;
  }
}

class LocationMarker {
  final LatLng position;
  final String nameEn;
  final String nameAr;
  CheckpointStatus status;
  DateTime lastUpdated;

  LocationMarker({
    required this.position,
    required this.nameEn,
    required this.nameAr,
    required this.status,
    required this.lastUpdated,
  });

  Color get color => getStatusColor(status);

  String getName(BuildContext context) {
    bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return isArabic ? nameAr : nameEn;
  }
}

class _MapPageState extends State<MapPage> with WidgetsBindingObserver {
  AppLifecycleState appLifecycleState = AppLifecycleState.resumed;
  bool isLanguageToggleDisabled = false;
  bool isThemeToggled = false;
  bool isNotificationsToggled = false;
  bool hasSearched = false;
  bool isFollowingUser = false;
  bool showLiveUpdates = true;
  double userHeading = 0.0;
  StreamSubscription? roadUpdatesSubscription;
  List<LocationMarker> previousMarkers = [];
  final TextEditingController nameController = TextEditingController();

  final LatLngBounds westBankBounds = LatLngBounds(
    LatLng(31.1, 34.7),
    LatLng(32.8, 35.8),
  );

  LatLng clampToBounds(LatLng pos, LatLngBounds bounds) {
    final lat = pos.latitude.clamp(bounds.south, bounds.north);
    final lng = pos.longitude.clamp(bounds.west, bounds.east);
    return LatLng(lat, lng);
  }

  CheckpointStatus _mapStatus(String status) {
    switch (status.trim()) {
      case "مفتوح":
      case "open":
        return CheckpointStatus.open;
      case "مغلق":
      case "closed":
        return CheckpointStatus.closed;
      case "أزمة":
      case "traffic":
        return CheckpointStatus.traffic;
      default:
        return CheckpointStatus.open; // fallback/default
    }
  }

  List<LocationMarker> checkpointMarkers = [];

  void loadMarkers() async {
    checkpointMarkers = await fetchCheckpointMarkers();
    // setState(() {}); // if inside a StatefulWidget
  }

  List<Map<String, dynamic>> suggestions = [];

  String _formatTimeAgo(BuildContext context, DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    if (diff.inMinutes < 1) return isArabic ? 'الآن' : 'Just now';
    if (diff.inMinutes < 60) {
      return isArabic ? '${diff.inMinutes} دقيقة' : '${diff.inMinutes} min ago';
    }
    if (diff.inHours < 24) {
      return isArabic ? '${diff.inHours} ساعة' : '${diff.inHours} hr ago';
    }
    return isArabic ? '${diff.inDays} يوم' : '${diff.inDays} days ago';
  }

  Future<List<LocationMarker>> fetchCheckpointMarkers() async {
    List<LocationMarker> markers = [];

    try {
      final snapshot =
          await FirebaseFirestore.instance.collection('Gate').get();

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final post = data['post'] as List<dynamic>? ?? [];
        if (post.length >= 2) {
          final lat = double.tryParse(post[0].toString()) ?? 0.0;
          final lng = double.tryParse(post[1].toString()) ?? 0.0;
          final nameEn = data['nameEn'] ?? '';
          final nameAr = data['nameAr'] ?? '';
          final stutes = data['stutes'] ?? '';
          final status = _mapStatus(stutes);

          DateTime updatedAt;
          if (data['timestamp'] != null) {
            updatedAt = (data['timestamp'] as Timestamp).toDate();
          } else {
            updatedAt = DateTime(2025, 6, 20);
          }

          markers.add(
            LocationMarker(
              position: LatLng(lat, lng),
              nameEn: nameEn,
              nameAr: nameAr,
              status: status,
              lastUpdated: updatedAt,
            ),
          );
        }
      }
    } catch (e) {
      print("🔥 Error fetching markers: $e");
    }

    return markers;
  }

  TileLayer get openStreetMapTileLater => TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'dev.fleaflet.flutter_map.example',
  );

  LatLng defaultPosition = LatLng(31.9, 35.2);
  bool locationServiceOff = false;
  bool locationPermissionDenied = false;
  bool locationPermissionDeniedForever = false;
  bool notificationPermissionGranted = false;

  LatLng? currentPosition;
  late final MapController mapController;
  Stream<Position>? positionStream;
  StreamSubscription<Position>? positionSubscription;
  StreamSubscription<ServiceStatus>? serviceStatusSubscription;
  TextEditingController mapSearchingController = TextEditingController();

  final List<NotificationData> notifications = [];
  final GlobalKey<AnimatedListState> notifListKey =
      GlobalKey<AnimatedListState>();
  final List<NotificationData> notificationQueue = [];
  int currentTimerIndex = -1;

  bool hasShownInitialAlert = false;

  Future<void> initLocationUpdates({bool manualAlert = false}) async {
    positionSubscription?.cancel();

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    perm.PermissionStatus permissionStatus =
        await perm.Permission.locationWhenInUse.status;

    if (!serviceEnabled) {
      Position? lastPosition;
      try {
        lastPosition = await Geolocator.getLastKnownPosition();
      } catch (_) {}
      setState(() {
        locationServiceOff = true;
        locationPermissionDenied = false;
        locationPermissionDeniedForever = false;
        currentPosition =
            lastPosition != null
                ? LatLng(lastPosition.latitude, lastPosition.longitude)
                : (currentPosition ?? defaultPosition);
      });
      return;
    }

    if (permissionStatus.isDenied) {
      if (manualAlert) {
        permissionStatus = await perm.Permission.locationWhenInUse.request();
        if (permissionStatus.isDenied) {
          setState(() {
            locationServiceOff = false;
            locationPermissionDenied = true;
            locationPermissionDeniedForever = false;
            currentPosition = currentPosition ?? defaultPosition;
          });
          if (!hasShownInitialAlert) {
            hasShownInitialAlert = true;
            showLocationPermissionAlert();
          }
          return;
        }
      } else {
        setState(() {
          locationServiceOff = false;
          locationPermissionDenied = true;
          locationPermissionDeniedForever = false;
          currentPosition = currentPosition ?? defaultPosition;
        });
        return;
      }
    }

    if (permissionStatus.isPermanentlyDenied) {
      setState(() {
        locationServiceOff = false;
        locationPermissionDenied = false;
        locationPermissionDeniedForever = true;
        currentPosition = currentPosition ?? defaultPosition;
      });
      showLocationPermissionAlert();
      return;
    }

    setState(() {
      locationServiceOff = false;
      locationPermissionDenied = false;
      locationPermissionDeniedForever = false;
      hasShownInitialAlert = false;
    });

    final locationSettings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
    );

    positionStream = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    );
    positionSubscription = positionStream!.listen(
      (Position position) async {
        if (!mounted) return;
        final newLocation = LatLng(position.latitude, position.longitude);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setDouble('lastLat', position.latitude);
        await prefs.setDouble('lastLng', position.longitude);
        setState(() {
          currentPosition = newLocation;
          userHeading = position.heading;
          locationServiceOff = false;
          locationPermissionDenied = false;
          locationPermissionDeniedForever = false;
          if (isFollowingUser) {
            final safePosition = clampToBounds(
              currentPosition!,
              westBankBounds,
            );
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                mapController.move(safePosition, mapController.camera.zoom);
              }
            });
          }
        });
      },
      onError: (error) async {
        Position? lastPosition;
        try {
          lastPosition = await Geolocator.getLastKnownPosition();
        } catch (_) {}
        setState(() {
          locationServiceOff = true;
          locationPermissionDenied = false;
          locationPermissionDeniedForever = false;
          currentPosition =
              lastPosition != null
                  ? LatLng(lastPosition.latitude, lastPosition.longitude)
                  : (currentPosition ?? defaultPosition);
        });
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    positionSubscription?.cancel();
    serviceStatusSubscription?.cancel();
    roadUpdatesSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    appLifecycleState = state;
    if (state == AppLifecycleState.resumed) {
      initLocationUpdates();
      checkNotificationPermission();
    }
  }

  Future<List<Map<String, dynamic>>> searchLocationSuggestions(
    String query,
  ) async {
    String reqURL =
        'https://photon.komoot.io/api/?q=${Uri.encodeQueryComponent(query)}&lat=${currentPosition?.latitude}&lon=${currentPosition?.longitude}&limit=5';
    final url = Uri.parse(reqURL);
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = json.decode(utf8.decode(response.bodyBytes));
      final features = data['features'] as List;
      final filtered =
          features
              .where((feature) {
                final properties = feature['properties'];
                return ((properties['state'] == 'الضفة الغربية' ||
                        properties['state'] == 'יהודה ושומרון' ||
                        properties['state'] == 'Jerusalem')) &&
                    (properties['countrycode'] == 'PS' &&
                        (properties['osm_key'] == 'place'));
              })
              .map((feature) {
                final coords = feature['geometry']['coordinates'];
                final properties = feature['properties'];
                return {
                  'display_name': properties['name'],
                  'lat': coords[1],
                  'lon': coords[0],
                };
              })
              .toList();
      return filtered;
    } else {
      throw ('Photon API Error: ${response.statusCode}');
    }
  }

  double getCardWidth(BuildContext context, LocationMarker marker) {
    bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final name = marker.getName(context);
    final namePainter = TextPainter(
      text: TextSpan(
        text: name,
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      maxLines: 1,
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      locale: Localizations.localeOf(context),
    )..layout();

    final status =
        '${AppLocalizations.of(context)!.status}: ${getStatusText(context, marker.status)}';
    final statusPainter = TextPainter(
      text: TextSpan(text: status, style: TextStyle(fontSize: 14)),
      maxLines: 1,
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      locale: Localizations.localeOf(context),
    )..layout();

    final lastUpdated =
        '${AppLocalizations.of(context)!.lastUpdated}: ${_formatTimeAgo(context, marker.lastUpdated)}';
    final lastUpdatedPainter = TextPainter(
      text: TextSpan(text: lastUpdated, style: TextStyle(fontSize: 12)),
      maxLines: 1,
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      locale: Localizations.localeOf(context),
    )..layout();

    final maxTextWidth = [
      namePainter.width,
      statusPainter.width,
      lastUpdatedPainter.width,
    ].reduce((a, b) => a > b ? a : b);

    return maxTextWidth + 20;
  }

  void showNotification(NotificationData notif) {
    if (notifications.length < 3) {
      setState(() {
        notifications.add(notif);
        appearingNotifications.add(notifications.length - 1);
      });
      Future.delayed(Duration(milliseconds: 30), () {
        if (!mounted) return;
        setState(() {
          appearingNotifications.remove(notifications.length - 1);
        });
      });
      if (notifications.length == 1) {
        startNextNotificationTimer();
      }
    } else {
      notificationQueue.add(notif);
    }
  }

  bool serviceAlertOpen = false;

  void showLocationServiceAlert() {
    if (serviceAlertOpen) return;
    serviceAlertOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: Text(
              AppLocalizations.of(context)!.locationDisabled,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            content: Text(
              AppLocalizations.of(context)!.locationDisabledText,
              style: TextStyle(fontSize: 16),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  serviceAlertOpen = false;
                },
                child: Text(
                  AppLocalizations.of(context)!.ok,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                  ),
                ),
              ),
            ],
          ),
    );
  }

  void showNotificationPermissionAlert() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: Text(
              AppLocalizations.of(context)!.notificationsDisabled,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            content: Text(
              AppLocalizations.of(context)!.notificationsDisabledText,
            ),
            actions: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    child: Text(
                      AppLocalizations.of(context)!.cancel,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: themeColor,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      Navigator.pop(context);
                      alertDialogOpen = false;
                      await Geolocator.openAppSettings();
                    },
                    child: Text(
                      AppLocalizations.of(context)!.ok,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: themeColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
    );
  }

  bool alertDialogOpen = false;

  void showLocationPermissionAlert() {
    if (alertDialogOpen) return;
    alertDialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: Text(
              AppLocalizations.of(context)!.locationPermissionNeeded,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            content: Text(AppLocalizations.of(context)!.locationPermissionText),
            actions: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      alertDialogOpen = false;
                    },
                    child: Text(
                      AppLocalizations.of(context)!.cancel,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: themeColor,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      Navigator.pop(context);
                      alertDialogOpen = false;
                      await Geolocator.openAppSettings();
                    },
                    child: Text(
                      AppLocalizations.of(context)!.ok,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: themeColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
    );
  }

  void startNextNotificationTimer() {
    if (notifications.isEmpty) {
      return;
    }
    currentTimerIndex = 0;
    Future.delayed(Duration(seconds: 3), () async {
      if (!mounted) return;
      if (notifications.isNotEmpty && currentTimerIndex == 0) {
        setState(() {
          fadingNotifications.add(0);
        });
        await Future.delayed(const Duration(milliseconds: 350));
        if (!mounted) return;
        setState(() {
          fadingNotifications.remove(0);
          notifications.removeAt(0);
        });
        if (notificationQueue.isNotEmpty && notifications.length < 3) {
          final nextNotif = notificationQueue.removeAt(0);
          setState(() {
            notifications.add(nextNotif);
          });
        }
        if (notifications.isNotEmpty) {
          startNextNotificationTimer();
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    checkNotificationPermission();
    requestNotificationPermission();
    getNameFromEmailInFirestore().then((name) {
      setState(() {
        userName = name;
      });
    });
    SharedPreferences.getInstance().then((prefs) {
      final lat = prefs.getDouble('lastLat');
      final lng = prefs.getDouble('lastLng');
      if (lat != null && lng != null) {
        setState(() {
          currentPosition = LatLng(lat, lng);
        });
      }
      setState(() {
        isNotificationsToggled =
            prefs.getBool('notifications_enabled') ?? false;
        showLiveUpdates = prefs.getBool('live_updates_enabled') ?? true;
      });

      initLocationUpdates(manualAlert: true);
    });

    mapController = MapController();
    initLocalNotifications();

    if (globalPendingNotificationPayload == null) {
      isFollowingUser = true;
    }

    serviceStatusSubscription = Geolocator.getServiceStatusStream().listen((
      status,
    ) {
      if (status == ServiceStatus.enabled) {
        initLocationUpdates();
      } else if (status == ServiceStatus.disabled) {
        setState(() {
          locationServiceOff = true;
        });
      }
    });

    roadUpdatesSubscription = FirebaseFirestore.instance
        .collection('Gate')
        .snapshots()
        .listen((snapshot) {
          List<LocationMarker> updatedMarkers = [];
          for (var doc in snapshot.docs) {
            final data = doc.data();
            final post = data['post'] as List<dynamic>? ?? [];
            if (post.length >= 2) {
              final lat = double.tryParse(post[0].toString()) ?? 0.0;
              final lng = double.tryParse(post[1].toString()) ?? 0.0;
              final nameEn = data['nameEn'] ?? '';
              final nameAr = data['nameAr'] ?? '';
              final stutes = data['stutes'] ?? '';
              final status = _mapStatus(stutes);

              DateTime updatedAt;
              if (data['timestamp'] != null) {
                updatedAt = (data['timestamp'] as Timestamp).toDate();
              } else {
                updatedAt = DateTime(2025, 6, 20);
              }

              updatedMarkers.add(
                LocationMarker(
                  position: LatLng(lat, lng),
                  nameEn: nameEn,
                  nameAr: nameAr,
                  status: status,
                  lastUpdated: updatedAt,
                ),
              );
            }
          }

          // Notify only on real status changes
          for (final newMarker in updatedMarkers) {
            final oldMarker = previousMarkers.firstWhereOrNull(
              (m) => m.nameEn == newMarker.nameEn,
            );
            if (oldMarker != null && oldMarker.status != newMarker.status) {
              if (showLiveUpdates) notifyCheckpointStatusChange(newMarker);
            }
          }

          setState(() {
            checkpointMarkers = updatedMarkers;
            previousMarkers = List.from(
              updatedMarkers,
            ); // Save for next compare
          });
        });
  }

  Future<void> checkNotificationPermission() async {
    final status = await perm.Permission.notification.status;
    setState(() {
      notificationPermissionGranted = status.isGranted;
    });
  }

  Future<void> requestNotificationPermission() async {
    final status = await perm.Permission.notification.status;
    if (!status.isGranted) {
      final result = await perm.Permission.notification.request();
      setState(() {
        notificationPermissionGranted = result.isGranted;
      });
    } else {
      setState(() {
        notificationPermissionGranted = true;
      });
    }
  }

  String? pendingNotificationPayload;
  bool hasHandledInitialNotification = false;

  void handleNotificationTap(String payload) {
    final marker = checkpointMarkers.firstWhere(
      (m) => m.nameEn == payload,
      orElse: () => checkpointMarkers.first,
    );
    final safePosition = clampToBounds(marker.position, westBankBounds);
    setState(() {
      isFollowingUser = false;
      selectedMarker = marker;
      mapController.move(safePosition, mapController.camera.zoom);
    });
  }

  Future<void> initLocalNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('ic_stat_icon_mini');
    final InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final payload = response.payload;
        if (payload != null) {
          handleNotificationTap(payload);
        }
      },
    );

    // Handle notification tap when app is launched from terminated state
    final details =
        await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    final prefs = await SharedPreferences.getInstance();
    final lastHandledPayload = prefs.getString(
      'lastHandledNotificationPayload',
    );

    if (details?.didNotificationLaunchApp ?? false) {
      final payload = details!.notificationResponse?.payload;
      if (payload != null &&
          payload.isNotEmpty &&
          payload != lastHandledPayload) {
        globalPendingNotificationPayload = payload;
        globalHasHandledInitialNotification = false;
        await flutterLocalNotificationsPlugin.cancelAll();
        await prefs.setString('lastHandledNotificationPayload', payload);
      }
    }
  }

  Future<void> notifyCheckpointStatusChange(LocationMarker marker) async {
    showNotification(
      NotificationData(
        icon: Icons.info,
        color: marker.color,
        text:
            '${marker.getName(context)}: ${getStatusText(context, marker.status)}',
        marker: marker,
      ),
    );

    if (appLifecycleState != AppLifecycleState.resumed &&
        isNotificationsToggled) {
      await flutterLocalNotificationsPlugin.show(
        0,
        AppLocalizations.of(context)!.latestUpdates,
        '${marker.getName(context)}: ${getStatusText(context, marker.status)}',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'checkpoint_channel',
            'Checkpoint Updates',
            channelDescription: 'Notifications for checkpoint status changes',
            importance: Importance.max,
            priority: Priority.high,
            icon: 'ic_stat_icon_mini',
            silent: true,
          ),
        ),
        payload: marker.nameEn,
      );
    }
  }

  Widget buildLocationMarker(Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: color.withAlpha(150), width: 3),
          shape: BoxShape.circle,
          color: color.withAlpha(60),
        ),
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(Icons.location_on_rounded, color: Colors.black, size: 40),
              Container(width: 12, height: 12, color: Colors.black),
              Icon(Icons.location_on_rounded, color: color, size: 35),
            ],
          ),
        ),
      ),
    );
  }

  Set<int> fadingNotifications = {};
  Set<int> appearingNotifications = {};

  Widget buildMarkerInfoCard(BuildContext context, LocationMarker marker) {
    bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final cardWidth = getCardWidth(context, marker) + 40; // 40 for padding

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Material(
        elevation: 10,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: cardWidth,
          padding: EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: Theme.of(context).cardColor,
            boxShadow: [
              BoxShadow(
                color: marker.color.withAlpha(120),
                blurRadius: 4,
                spreadRadius: 2,
              ),
            ],
            border: Border.all(color: marker.color.withAlpha(100)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                marker.getName(context),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: marker.color,
                  fontSize: 20,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 4),
              Text(
                '${AppLocalizations.of(context)!.status}: ${getStatusText(context, marker.status)}',
                style: TextStyle(fontSize: 14),
                textAlign: isArabic ? TextAlign.right : TextAlign.left,
              ),
              Text(
                '${AppLocalizations.of(context)!.lastUpdated}: ${_formatTimeAgo(context, marker.lastUpdated)}',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).hintColor,
                ),
                textAlign: isArabic ? TextAlign.right : TextAlign.left,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildNotificationCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String text,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withAlpha(220),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: color.withAlpha(50),
              blurRadius: 16,
              spreadRadius: 0.6,
              offset: Offset(2, 2),
              blurStyle: BlurStyle.inner,
            ),
          ],
          border: Border.all(color: color.withAlpha(100)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
              decoration: BoxDecoration(
                color: color.withAlpha(50),
                shape: BoxShape.circle,
              ),
              padding: EdgeInsets.all(4),
              child: Icon(icon, color: color, size: 20),
            ),
            SizedBox(width: 10),
            Text(
              text,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    bool noLocationDetected =
        locationServiceOff ||
        locationPermissionDenied ||
        locationPermissionDeniedForever;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (globalPendingNotificationPayload != null &&
          currentPosition != null &&
          !globalHasHandledInitialNotification) {
        handleNotificationTap(globalPendingNotificationPayload!);
        globalPendingNotificationPayload = null;
        globalHasHandledInitialNotification = true;
      }
    });
    return Scaffold(
      resizeToAvoidBottomInset: false,
      drawerEnableOpenDragGesture: false,
      drawer: Drawer(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 30),
              decoration: BoxDecoration(
                color: Colors.blue[700],
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(25),
                ),
              ),
              child: Column(
                children: [
                  Image.asset(
                    'lib/images/logo.png',
                    width: 220,
                    color: Theme.of(context).textTheme.displayLarge!.color,
                  ),
                  SizedBox(height: 10),
                  Row(
                    spacing: 8,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.person_outlined),
                      Text(
                        userName ?? 'Loading...',
                        style: TextStyle(
                          color:
                              Theme.of(context).textTheme.displayMedium!.color,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                spacing: 25,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(
                          left: isArabic ? 0 : 30,
                          right: isArabic ? 30 : 0,
                          top: 20,
                          bottom: 2,
                        ),
                        child: Text(
                          '${AppLocalizations.of(context)!.changeName}:',
                        ),
                      ),
                      Row(
                        spacing: 10,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 200,
                            height: 50,
                            child: TextField(
                              controller: nameController,
                              keyboardAppearance: Theme.of(context).brightness,
                              decoration: InputDecoration(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 15,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderSide: BorderSide(
                                    width: 2,
                                    color: themeColor,
                                  ),
                                  borderRadius: BorderRadius.circular(25),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderSide: BorderSide(
                                    color: Colors.transparent,
                                  ),
                                  borderRadius: BorderRadius.circular(25),
                                ),
                                filled: true,
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.blue,
                            ),
                            child: IconButton(
                              onPressed: () async {
                                final newName = nameController.text.trim();
                                if (newName.isEmpty) return;
                                final user = FirebaseAuth.instance.currentUser;
                                if (user != null) {
                                  await FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(user.uid)
                                      .update({'name': newName});
                                  setState(() {
                                    userName = newName;
                                  });
                                  nameController.clear();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Name updated!')),
                                  );
                                }
                              },
                              icon: Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    spacing: 10,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.language, size: 45, color: Colors.blue),
                      GestureDetector(
                        onTap:
                            isLanguageToggleDisabled
                                ? null
                                : () async {
                                  setState(() {
                                    isLanguageToggleDisabled = true;
                                  });
                                  // Save language to SharedPreferences
                                  final prefs =
                                      await SharedPreferences.getInstance();
                                  final newLocale = Locale(
                                    isArabic ? 'en' : 'ar',
                                  );
                                  await prefs.setString(
                                    'locale',
                                    newLocale.languageCode,
                                  );
                                  widget.setLocale(newLocale);
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted) {
                                      setState(() {
                                        isLanguageToggleDisabled = false;
                                      });
                                    }
                                  });
                                },
                        child: Container(
                          width: 220,
                          height: 45,
                          decoration: BoxDecoration(
                            color: Theme.of(context).focusColor,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Stack(
                            children: [
                              AnimatedAlign(
                                duration: Duration(milliseconds: 400),
                                curve: Curves.easeInOutCubic,
                                alignment:
                                    isArabic
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.all(5),
                                  child: Container(
                                    width: 100,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: Colors.blue,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children:
                                    isArabic
                                        ? [
                                          Expanded(
                                            child: Center(
                                              child: Text(
                                                "العربية",
                                                style: TextStyle(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Center(
                                              child: Text(
                                                "English",
                                                style: TextStyle(
                                                  fontSize: 22,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.black,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ]
                                        : [
                                          Expanded(
                                            child: Center(
                                              child: Text(
                                                "English",
                                                style: TextStyle(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Center(
                                              child: Text(
                                                "العربية",
                                                style: TextStyle(
                                                  fontSize: 22,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.black,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: NotificationListener<
                      OverscrollIndicatorNotification
                    >(
                      onNotification: (notification) {
                        notification.disallowIndicator();
                        return false;
                      },
                      child: ListView(
                        padding: EdgeInsets.all(0),
                        children: [
                          ListTile(
                            leading: Icon(
                              Icons.dark_mode_rounded,
                              size: 40,
                              color: Colors.blue,
                            ),
                            title: Text(
                              AppLocalizations.of(context)!.darkMode,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            trailing: Switch(
                              value:
                                  Theme.of(context).brightness ==
                                  Brightness.dark,
                              activeTrackColor: Colors.blue,
                              onChanged: (bool value) async {
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.setString(
                                  'themeMode',
                                  value ? 'dark' : 'light',
                                );
                                widget.setThemeMode(
                                  value ? ThemeMode.dark : ThemeMode.light,
                                );
                              },
                            ),
                          ),
                          ListTile(
                            leading: Icon(
                              Icons.notifications,
                              size: 40,
                              color: Colors.blue,
                            ),
                            title: Text(
                              AppLocalizations.of(context)!.notifications,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            trailing: Switch(
                              value: isNotificationsToggled,
                              activeTrackColor: Colors.blue,
                              onChanged:
                                  notificationPermissionGranted
                                      ? (bool value) async {
                                        setState(() {
                                          isNotificationsToggled = value;
                                        });
                                        final prefs =
                                            await SharedPreferences.getInstance();
                                        await prefs.setBool(
                                          'notifications_enabled',
                                          value,
                                        );
                                      }
                                      : (bool value) {
                                        showNotificationPermissionAlert();
                                      },
                            ),
                          ),
                          ListTile(
                            leading: Icon(
                              Icons.crisis_alert,
                              size: 40,
                              color: Colors.blue,
                            ),
                            title: Text(
                              AppLocalizations.of(context)!.liveUpdates,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            trailing: Switch(
                              value: showLiveUpdates,
                              activeTrackColor: Colors.blue,
                              onChanged: (bool value) async {
                                setState(() {
                                  showLiveUpdates = value;
                                });
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.setBool(
                                  'live_updates_enabled',
                                  value,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: GestureDetector(
                onTap: () {
                  logout() async {
                    await signOutUser();
                    if (!mounted) return;
                    Navigator.pop(context);
                    Navigator.pop(context);
                  }

                  logout();
                },
                child: Container(
                  width: 140,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Theme.of(context).focusColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Text(
                        AppLocalizations.of(context)!.logOut,
                        style: TextStyle(
                          fontSize: isArabic ? 14 : 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Icon(Icons.logout, color: Colors.blue, size: 30),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: Container(
        decoration:
            noLocationDetected
                ? BoxDecoration(
                  border: Border.symmetric(
                    vertical: BorderSide(color: Colors.red, width: 4),
                  ),
                )
                : null,
        child: Stack(
          ///////////////////////////////////////////////// Map //////////////////////////////////////////////
          children: [
            currentPosition == null
                ? Center(child: CircularProgressIndicator(color: themeColor))
                : FlutterMap(
                  mapController: mapController,
                  options: MapOptions(
                    onTap: (tapPosition, latLng) {
                      setState(() {
                        selectedMarker = null;
                        hasSearched = false;
                        FocusScope.of(context).unfocus();
                      });
                    },
                    onPositionChanged: (camera, hasGesture) {
                      final safeCenter = clampToBounds(
                        camera.center,
                        westBankBounds,
                      );
                      if (camera.center != safeCenter) {
                        mapController.move(safeCenter, camera.zoom);
                        return;
                      }
                      if (hasGesture) {
                        setState(() {
                          isFollowingUser = false;
                          selectedMarker = null;
                          hasSearched = false;
                          FocusScope.of(context).unfocus();
                        });
                      }
                    },
                    initialCenter: currentPosition!,
                    initialZoom: 12,
                    maxZoom: 17,
                    minZoom: 10,
                    cameraConstraint: CameraConstraint.contain(
                      bounds: westBankBounds,
                    ),
                  ),
                  children: [
                    openStreetMapTileLater,
                    MarkerLayer(
                      markers: [
                        Marker(
                          width: 35,
                          height: 35,
                          point: currentPosition!,
                          child: Builder(
                            builder: (context) {
                              return Transform.rotate(
                                angle:
                                    noLocationDetected
                                        ? MapCamera.of(context).rotation *
                                            -(pi / 180)
                                        : userHeading * (pi / 180),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color:
                                        noLocationDetected
                                            ? Colors.red
                                            : Colors.blue,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withAlpha(150),
                                        blurRadius: 6,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                  child: Builder(
                                    builder: (context) {
                                      double iconPadding =
                                          noLocationDetected ? 0 : 4;
                                      return Padding(
                                        padding: EdgeInsets.only(
                                          bottom: iconPadding,
                                        ),
                                        child: Icon(
                                          noLocationDetected
                                              ? Icons.wrong_location
                                              : Icons.navigation_rounded,
                                          color: Colors.white,
                                          size: 28,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        ...checkpointMarkers.map(
                          (marker) => Marker(
                            width: 60,
                            height: 60,
                            point: marker.position,
                            child: Builder(
                              builder: (context) {
                                final mapCamera = MapCamera.maybeOf(context);
                                if (mapCamera == null) {
                                  return buildLocationMarker(marker.color, () {
                                    setState(() {
                                      selectedMarker = marker;
                                    });
                                  });
                                }
                                final mapRotation =
                                    mapCamera.rotation * -(pi / 180);
                                return Transform.rotate(
                                  angle: mapRotation,
                                  child: buildLocationMarker(marker.color, () {
                                    setState(() {
                                      selectedMarker = marker;
                                    });
                                  }),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (selectedMarker != null)
                      Builder(
                        builder: (context) {
                          final mapCamera = MapCamera.of(context);
                          final offset = mapCamera.latLngToScreenOffset(
                            selectedMarker!.position,
                          );
                          return Positioned(
                            left: offset.dx,
                            top: offset.dy - 140,
                            child: Transform.translate(
                              offset: Offset(
                                -0.5 * getCardWidth(context, selectedMarker!) -
                                    20,
                                0,
                              ),
                              child: buildMarkerInfoCard(
                                context,
                                selectedMarker!,
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
            if (showLiveUpdates)
              Positioned(
                top: 120,
                left: isArabic ? null : 10,
                right: isArabic ? 10 : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(notifications.length, (index) {
                    final notif = notifications[index];
                    final isAppearing = appearingNotifications.contains(index);
                    final isFading = fadingNotifications.contains(index);
                    return AnimatedOpacity(
                      duration: const Duration(milliseconds: 350),
                      opacity: isAppearing || isFading ? 0.0 : 1.0,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: buildNotificationCard(
                          context,
                          icon: notif.icon,
                          color: notif.color,
                          text: notif.text,
                          onTap:
                              notif.marker != null
                                  ? () {
                                    final safePosition = clampToBounds(
                                      notif.marker!.position,
                                      westBankBounds,
                                    );
                                    setState(() {
                                      isFollowingUser = false;
                                      selectedMarker = notif.marker;
                                      mapController.move(
                                        safePosition,
                                        mapController.camera.zoom,
                                      );
                                    });
                                  }
                                  : null,
                        ),
                      ),
                    );
                  }),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 45),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Builder(
                    builder: (context) {
                      return GestureDetector(
                        onTap: () {
                          Scaffold.of(context).openDrawer();
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.blue.withAlpha(180),
                            shape: BoxShape.circle,
                          ),
                          width: 50,
                          height: 50,
                          margin: EdgeInsets.only(top: 15),
                          child: Icon(
                            Icons.menu,
                            color: Theme.of(context).cardColor,
                            size: 35,
                          ),
                        ),
                      );
                    },
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${AppLocalizations.of(context)!.welcome}! ${userName ?? ''}',
                        style: TextStyle(color: Colors.grey[800]),
                      ),
                      SizedBox(
                        height: 40,
                        width: 250,
                        child: TextField(
                          keyboardAppearance: Theme.of(context).brightness,
                          onChanged: (value) async {
                            if (value.length > 2) {
                              try {
                                final results = await searchLocationSuggestions(
                                  value,
                                );
                                if (!mounted) return;
                                setState(() {
                                  suggestions = results;
                                  hasSearched = true;
                                });
                              } catch (e) {
                                throw ('Error during location search: $e');
                              }
                            } else {
                              if (!mounted) return;
                              setState(() {
                                suggestions = [];
                                hasSearched = false;
                              });
                            }
                          },
                          controller: mapSearchingController,
                          decoration: InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 14,
                            ),
                            suffixIcon: Icon(Icons.search, size: 25),
                            hintText: AppLocalizations.of(context)!.search,
                            hintStyle: TextStyle(color: Colors.grey),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                width: 2,
                                color: themeColor,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(width: 2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            filled: true,
                          ),
                        ),
                      ),
                      if (hasSearched && mapSearchingController.text.length > 2)
                        Flexible(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxHeight: 250),
                            child: Container(
                              width: 240,
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(4),
                                  bottom: Radius.circular(15),
                                ),
                              ),
                              child:
                                  suggestions.isNotEmpty
                                      ? ListView.builder(
                                        shrinkWrap: true,
                                        itemCount: suggestions.length,
                                        itemBuilder: (context, index) {
                                          final suggestion = suggestions[index];
                                          return ListTile(
                                            title: Text(
                                              suggestion['display_name'],
                                            ),
                                            leading: Icon(
                                              Icons.location_on_rounded,
                                            ),
                                            onTap: () {
                                              isFollowingUser = false;
                                              FocusScope.of(context).unfocus();
                                              final newLocation = LatLng(
                                                suggestion['lat'],
                                                suggestion['lon'],
                                              );
                                              final safePosition =
                                                  clampToBounds(
                                                    newLocation,
                                                    westBankBounds,
                                                  );
                                              mapController.move(
                                                safePosition,
                                                12,
                                              );
                                              setState(() {
                                                suggestions = [];
                                                hasSearched = false;
                                                mapSearchingController.clear();
                                              });
                                            },
                                          );
                                        },
                                      )
                                      : Center(
                                        heightFactor: 4,
                                        child: Text(
                                          AppLocalizations.of(
                                            context,
                                          )!.noResultsFound,
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              right: isArabic ? null : 15,
              left: isArabic ? 15 : null,
              bottom: 100,
              child: FloatingActionButton(
                onPressed: () async {
                  if (locationPermissionDenied ||
                      locationPermissionDeniedForever) {
                    initLocationUpdates(manualAlert: true);
                  } else if (locationServiceOff) {
                    showLocationServiceAlert();
                  } else {
                    final safePosition = clampToBounds(
                      currentPosition!,
                      westBankBounds,
                    );
                    mapController.move(safePosition, mapController.camera.zoom);
                    isFollowingUser = true;
                  }
                },
                backgroundColor:
                    (locationPermissionDenied ||
                            locationPermissionDeniedForever ||
                            locationServiceOff)
                        ? Colors.red
                        : Colors.blue,
                child: Icon(
                  (locationPermissionDenied || locationPermissionDeniedForever)
                      ? Icons.location_disabled
                      : (locationServiceOff
                          ? Icons.location_off_rounded
                          : Icons.my_location),
                  color: Theme.of(context).cardColor,
                ),
              ),
            ),
            DraggableScrollableSheet(
              initialChildSize: 0.085,
              minChildSize: 0.085,
              maxChildSize: 0.35,
              snap: true,
              builder: (context, controller) {
                final sortedMarkers = List<LocationMarker>.from(
                  checkpointMarkers,
                )..sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                    color: Theme.of(context).canvasColor,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(100),
                        blurRadius: 40,
                        spreadRadius: 5,
                        offset: Offset(0, -5),
                      ),
                    ],
                  ),
                  child: NotificationListener<OverscrollIndicatorNotification>(
                    onNotification: (notification) {
                      notification.disallowIndicator();
                      return false;
                    },
                    child: CustomScrollView(
                      controller: controller,
                      slivers: [
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: SheetHeaderDelegate(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 16,
                                    bottom: 8,
                                  ),
                                  child: Center(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        width: 120,
                                        height: 8,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.update,
                                        color: Colors.blue[700],
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        AppLocalizations.of(
                                          context,
                                        )!.latestUpdates,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 18,
                                          color: Colors.blue[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            minExtent: 70,
                            maxExtent: 85,
                          ),
                        ),
                        SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final marker = sortedMarkers[index];
                            return Card(
                              margin: EdgeInsets.symmetric(
                                horizontal: 26,
                                vertical: 8,
                              ),
                              elevation: 4,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: marker.color.withAlpha(120),
                                  width: 2,
                                ),
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: marker.color.withAlpha(60),
                                  child: Icon(
                                    Icons.location_on,
                                    color: marker.color,
                                  ),
                                ),
                                title: Text(
                                  marker.getName(context),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: marker.color,
                                    fontSize: 18,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(height: 2),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${AppLocalizations.of(context)!.status}: ',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                        Text(
                                          getStatusText(context, marker.status),
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: marker.color,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      '${AppLocalizations.of(context)!.lastUpdated}: ${_formatTimeAgo(context, marker.lastUpdated)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                                onTap: () {
                                  setState(() {
                                    isFollowingUser = false;
                                    selectedMarker = marker;
                                    final safePosition = clampToBounds(
                                      marker.position,
                                      westBankBounds,
                                    );
                                    mapController.move(
                                      safePosition,
                                      mapController.camera.zoom,
                                    );
                                  });
                                },
                              ),
                            );
                          }, childCount: sortedMarkers.length),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
