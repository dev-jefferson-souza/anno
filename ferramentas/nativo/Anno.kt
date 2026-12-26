package dev.jefferson.videos

import android.app.Activity
import android.app.Application
import android.os.Bundle
import android.os.PowerManager
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel

/**
 * Deixa o processador dormir enquanto o som está pausado.
 *
 * O audio_service segura o processador acordado do primeiro play até o serviço
 * acabar, inclusive na pausa, e não oferece outra saída. Aqui só essa trava é
 * solta: a notificação e o serviço continuam. No próximo play, o próprio
 * audio_service pega a trava de novo.
 */
class Anno : Application(), Application.ActivityLifecycleCallbacks {
    private var ligadoEm: FlutterEngine? = null

    override fun onCreate() {
        super.onCreate()
        registerActivityLifecycleCallbacks(this)
    }

    override fun onActivityStarted(activity: Activity) {
        val motor = FlutterEngineCache.getInstance()
            .get(AudioServicePlugin.getFlutterEngineId()) ?: return
        if (motor === ligadoEm) return
        ligadoEm = motor
        MethodChannel(motor.dartExecutor.binaryMessenger, "anno/energia")
            .setMethodCallHandler { chamada, resposta ->
                if (chamada.method == "descansar") {
                    resposta.success(descansar())
                } else {
                    resposta.notImplemented()
                }
            }
    }

    private fun descansar(): String = try {
        val classe = Class.forName("com.ryanheise.audioservice.AudioService")
        val servico = classe.getDeclaredField("instance")
            .apply { isAccessible = true }.get(null)
        val trava = servico?.let {
            classe.getDeclaredField("wakeLock")
                .apply { isAccessible = true }.get(it) as PowerManager.WakeLock?
        }
        when {
            servico == null || trava == null -> "sem servico"
            classe.getMethod("isPlaying").invoke(servico) == true -> "tocando"
            !trava.isHeld -> "ja solta"
            else -> {
                trava.release()
                "solta"
            }
        }
    } catch (e: Exception) {
        "falhou: $e"
    }

    override fun onActivityCreated(activity: Activity, estado: Bundle?) = Unit
    override fun onActivityResumed(activity: Activity) = Unit
    override fun onActivityPaused(activity: Activity) = Unit
    override fun onActivityStopped(activity: Activity) = Unit
    override fun onActivitySaveInstanceState(activity: Activity, estado: Bundle) = Unit
    override fun onActivityDestroyed(activity: Activity) = Unit
}
