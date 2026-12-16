# Google Mobile Ads pulls in WorkManager, which builds its Room database by reflection
# (WorkDatabase_Impl). Without these rules R8 strips or renames it and the app crashes
# on launch with "Failed to create an instance of androidx.work.impl.WorkDatabase".
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.impl.** extends androidx.room.RoomDatabase { *; }
-keep class androidx.room.** { *; }
-keep class androidx.work.** { *; }
-dontwarn androidx.room.**
-dontwarn androidx.work.**
