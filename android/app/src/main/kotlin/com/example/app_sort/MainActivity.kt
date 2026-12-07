package com.example.app_sort

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.graphics.Bitmap
import android.graphics.Canvas
import android.util.Base64
import java.io.ByteArrayOutputStream
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val channelName = "appsort/apps"
    private val preferences by lazy { getSharedPreferences("appsort", MODE_PRIVATE) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listApps" -> result.success(listApps())
                    "getState" -> result.success(loadState())
                    "saveState" -> {
                        val assignments = call.argument<Map<String, String>>("assignments") ?: emptyMap()
                        val favorites = call.argument<List<String>>("favorites") ?: emptyList()
                        val state = JSONObject()
                            .put("assignments", JSONObject(assignments))
                            .put("favorites", JSONArray(favorites))
                            .put("manual", JSONArray(call.argument<List<String>>("manual") ?: emptyList<String>()))
                            .put("version", call.argument<Int>("version") ?: 0)
                        preferences.edit().putString("state", state.toString()).apply()
                        result.success(null)
                    }
                    "launchApp" -> {
                        val packageName = call.argument<String>("package")
                        val launch = packageName?.let { packageManager.getLaunchIntentForPackage(it) }
                        if (launch == null) result.error("NOT_FOUND", "앱을 실행할 수 없습니다", null)
                        else {
                            try {
                                startActivity(launch)
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("LAUNCH_FAILED", error.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun listApps(): List<Map<String, String>> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val activities = if (Build.VERSION.SDK_INT >= 33) {
            packageManager.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(intent, 0)
        }
        return activities.map { info ->
            mapOf(
                "name" to info.loadLabel(packageManager).toString(),
                "package" to info.activityInfo.packageName,
                "icon" to try {
                    val drawable = info.loadIcon(packageManager)
                    val bitmap = Bitmap.createBitmap(96, 96, Bitmap.Config.ARGB_8888)
                    drawable.setBounds(0, 0, 96, 96)
                    drawable.draw(Canvas(bitmap))
                    val bytes = ByteArrayOutputStream()
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, bytes)
                    bitmap.recycle()
                    Base64.encodeToString(bytes.toByteArray(), Base64.NO_WRAP)
                } catch (_: Exception) { "" },
            )
        }.filter { it["package"] != packageName }
            .distinctBy { it["package"] }
    }

    private fun loadState(): Map<String, Any> {
        val state = try {
            JSONObject(preferences.getString("state", "{}") ?: "{}")
        } catch (_: Exception) {
            JSONObject()
        }
        val rawAssignments = state.optJSONObject("assignments") ?: JSONObject()
        val assignments = mutableMapOf<String, String>()
        rawAssignments.keys().forEach { key -> assignments[key] = rawAssignments.optString(key) }
        val rawFavorites = state.optJSONArray("favorites") ?: JSONArray()
        val favorites = (0 until rawFavorites.length()).map { rawFavorites.optString(it) }
        val rawManual = state.optJSONArray("manual") ?: JSONArray()
        val manual = (0 until rawManual.length()).map { rawManual.optString(it) }
        return mapOf("assignments" to assignments, "favorites" to favorites, "manual" to manual, "version" to state.optInt("version", 0))
    }
}
