package dev.jefferson.videos

import android.app.Activity
import android.app.ActivityManager
import android.app.Application
import android.app.ApplicationExitInfo
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import androidx.annotation.RequiresApi
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Duas coisas que o Flutter não alcança: deixar o processador dormir na pausa
 * e contar por que o app fechou sozinho.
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
        guardarErroFatal()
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
        MethodChannel(motor.dartExecutor.binaryMessenger, "anno/diagnostico")
            .setMethodCallHandler { chamada, resposta ->
                if (chamada.method == "quedas") {
                    Thread {
                        val lidas = try {
                            quedas()
                        } catch (e: Exception) {
                            listOf("Não deu para ler os fechamentos: $e")
                        }
                        Handler(Looper.getMainLooper()).post { resposta.success(lidas) }
                    }.start()
                } else {
                    resposta.notImplemented()
                }
            }
    }

    /** O erro fatal vai para um arquivo, e o Android segue como sempre. */
    private fun guardarErroFatal() {
        val antes = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { linha, erro ->
            try {
                arquivoDoErro().writeText(
                    "Linha ${linha.name}\n" +
                        erro.stackTraceToString().lineSequence().take(40).joinToString("\n")
                )
            } catch (_: Throwable) {
                // Guardar é só um extra. O app já está caindo.
            }
            antes?.uncaughtException(linha, erro)
        }
    }

    private fun arquivoDoErro() = File(cacheDir, "anno_erro_fatal.txt")

    private fun quando(ms: Long) =
        SimpleDateFormat("dd/MM HH:mm:ss", Locale.ROOT).format(Date(ms))

    /** Fechamentos dos últimos três dias que ninguém pediu, do mais novo ao mais antigo. */
    private fun quedas(): List<String> {
        val desde = System.currentTimeMillis() - 3L * 24 * 60 * 60 * 1000
        val saida = mutableListOf<String>()
        val erro = arquivoDoErro()
        if (erro.lastModified() > desde) {
            saida += "${quando(erro.lastModified())}  erro fatal\n${erro.readText()}"
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) saida += fechamentos(desde)
        return saida
    }

    @RequiresApi(Build.VERSION_CODES.R)
    private fun fechamentos(desde: Long): List<String> {
        // Os números são de versões do Android mais novas que as constantes.
        val nomes = mapOf(
            ApplicationExitInfo.REASON_UNKNOWN to "motivo desconhecido",
            ApplicationExitInfo.REASON_SIGNALED to "encerrado por sinal",
            ApplicationExitInfo.REASON_LOW_MEMORY to "faltou memória",
            ApplicationExitInfo.REASON_CRASH to "erro fatal",
            ApplicationExitInfo.REASON_CRASH_NATIVE to "erro fatal em biblioteca nativa",
            ApplicationExitInfo.REASON_ANR to "app travado",
            ApplicationExitInfo.REASON_INITIALIZATION_FAILURE to "falha ao iniciar",
            ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE to "gastou recursos demais",
            ApplicationExitInfo.REASON_DEPENDENCY_DIED to "algo de que dependia caiu",
            ApplicationExitInfo.REASON_OTHER to "encerrado pelo sistema",
            14 to "congelado pelo sistema"
        )
        return getSystemService(ActivityManager::class.java)
            .getHistoricalProcessExitReasons(packageName, 0, 16)
            .filter { it.timestamp > desde && it.reason in nomes }
            .take(5)
            .map { f ->
                val onde = when {
                    f.importance <= 100 -> "na tela"
                    f.importance <= 125 -> "tocando fora da tela"
                    else -> "em segundo plano"
                }
                "${quando(f.timestamp)}  ${nomes[f.reason]}, $onde, " +
                    "código ${f.status}, ${f.rss / 1024} MB: ${f.description ?: "sem detalhe"}" +
                    rastro(f)
            }
    }

    @RequiresApi(Build.VERSION_CODES.R)
    private fun rastro(f: ApplicationExitInfo): String = try {
        val linhas = f.traceInputStream?.use { entrada ->
            val texto = String(entrada.readBytes(), Charsets.ISO_8859_1)
            if (f.reason == ApplicationExitInfo.REASON_ANR) {
                texto.lineSequence().dropWhile { !it.startsWith("\"main\"") }.take(30).toList()
            } else {
                // Vem em binário. Só os nomes de função e de biblioteca servem.
                Regex("[\\x20-\\x7e]{5,200}").findAll(texto).map { it.value }
                    .filter { t -> pistas.any { it in t } }.distinct().take(40).toList()
            }
        }
        if (linhas.isNullOrEmpty()) "" else linhas.joinToString("\n  ", "\n  ")
    } catch (e: Exception) {
        "\n  sem rastro: $e"
    }

    private val pistas = listOf(".so", "SIG", "SEGV", "bort", "::", "_Z")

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
