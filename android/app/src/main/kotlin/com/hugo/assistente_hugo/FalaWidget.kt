package com.hugo.assistente_hugo

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.view.View
import android.widget.TextView
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONException
import org.json.JSONObject
import java.util.UUID

/**
 * Telinha do microfone do widget: ouve, anota na aba aberta e fecha, sem abrir o app.
 * Uma pausa curta não corta a frase (mesma ideia de lib/escuta.dart).
 * Quem entende a frase e grava é o Flutter (lib/fala_widget.dart).
 */
class FalaWidget : Activity(), RecognitionListener, SharedPreferences.OnSharedPreferenceChangeListener {
    private enum class Fase { OUVINDO, FECHANDO, ANOTANDO, FIM }

    private val relogio = Handler(Looper.getMainLooper())
    private var ouvido: SpeechRecognizer? = null
    private var fase = Fase.OUVINDO
    private var pronto = ""
    private var parcial = ""
    private var aba = "tarefas"
    private var widget = 0
    private var idFala = ""

    private lateinit var titulo: TextView
    private lateinit var texto: TextView
    private lateinit var cancelar: TextView
    private lateinit var botao: TextView

    private val dados get() = HomeWidgetPlugin.getData(this)
    private val frase get() = listOf(pronto, parcial).filter { it.isNotEmpty() }.joinToString(" ")
    private val silencio = Runnable { terminar() }
    private val religar = Runnable { ligar() }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.tela_fala)
        titulo = findViewById(R.id.fala_titulo)
        texto = findViewById(R.id.fala_texto)
        cancelar = findViewById(R.id.fala_cancelar)
        botao = findViewById(R.id.fala_pronto)
        aba = intent.data?.getQueryParameter("aba") ?: "tarefas"
        widget = intent.data?.getQueryParameter("w")?.toIntOrNull() ?: 0
        cancelar.setOnClickListener { finish() }
        findViewById<View>(R.id.fora).setOnClickListener { finish() }

        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            comecar()
        } else {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 1)
        }
    }

    override fun onRequestPermissionsResult(codigo: Int, permissoes: Array<out String>, r: IntArray) {
        super.onRequestPermissionsResult(codigo, permissoes, r)
        if (r.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            comecar()
        } else {
            falhou("Para falar, libere o microfone para o Assistente nos ajustes do celular.")
        }
    }

    private fun comecar() {
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            falhou("Este celular não tem o reconhecimento de voz ligado.")
            return
        }
        pronto = ""
        parcial = ""
        fase = Fase.OUVINDO
        titulo.text = when (aba) {
            "trabalhos" -> "Ouvindo… novo trabalho"
            "notas" -> "Ouvindo… nova nota"
            "mercado" -> "Ouvindo… lista do mercado"
            else -> "Ouvindo… nova tarefa"
        }
        texto.setTextColor(getColor(R.color.widget_apagado))
        texto.text = when (aba) {
            "trabalhos" -> "Ex.: aniversário da Júlia, sábado às 19, local Âmbar, quanto cobrei 800"
            "notas" -> "Fale a nota"
            "mercado" -> "Ex.: arroz, feijão e detergente"
            else -> "Ex.: editar o vídeo da Ana na sexta"
        }
        cancelar.visibility = View.VISIBLE
        botao.visibility = View.VISIBLE
        botao.text = "Pronto"
        botao.setOnClickListener { terminar() }
        contarSilencio(9000)
        ouvido?.destroy()
        ouvido = SpeechRecognizer.createSpeechRecognizer(this).also { it.setRecognitionListener(this) }
        ligar()
    }

    private fun ligar() {
        if (fase != Fase.OUVINDO) return
        pronto = frase
        parcial = ""
        ouvido?.startListening(
            Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "pt-BR")
                .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                .putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName),
        )
    }

    private fun religarEm(ms: Long) {
        relogio.removeCallbacks(religar)
        relogio.postDelayed(religar, ms)
    }

    private fun contarSilencio(ms: Long) {
        relogio.removeCallbacks(silencio)
        relogio.postDelayed(silencio, ms)
    }

    private fun recebeu(b: Bundle?) {
        val t = b?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim().orEmpty()
        if (t.isEmpty() || t == parcial) return
        parcial = t
        if (fase == Fase.OUVINDO) contarSilencio(5000)
        texto.setTextColor(getColor(R.color.widget_texto))
        texto.text = frase
    }

    override fun onPartialResults(b: Bundle?) {
        if (fase == Fase.OUVINDO || fase == Fase.FECHANDO) recebeu(b)
    }

    override fun onResults(b: Bundle?) {
        if (fase != Fase.OUVINDO && fase != Fase.FECHANDO) return
        recebeu(b)
        pronto = frase
        parcial = ""
        if (fase == Fase.FECHANDO) enviar() else religarEm(150)
    }

    override fun onError(erro: Int) {
        if (fase == Fase.FECHANDO) {
            enviar()
            return
        }
        if (fase != Fase.OUVINDO) return
        when (erro) {
            // Só pausas ou tropeços ao ligar de novo: continua ouvindo.
            SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT,
            SpeechRecognizer.ERROR_CLIENT, SpeechRecognizer.ERROR_RECOGNIZER_BUSY,
            -> religarEm(400)
            else -> when {
                // Aproveita o que já foi entendido.
                frase.isNotEmpty() -> enviar()
                erro == SpeechRecognizer.ERROR_NETWORK || erro == SpeechRecognizer.ERROR_NETWORK_TIMEOUT ->
                    falhou("A voz precisa de internet. Confira a conexão.")
                erro == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ->
                    falhou("Libere o microfone nos ajustes do celular.")
                else -> falhou("O microfone falhou (código $erro).")
            }
        }
    }

    /** Tocou em Pronto ou ficou em silêncio: espera a última palavra e anota. */
    private fun terminar() {
        if (fase != Fase.OUVINDO) return
        fase = Fase.FECHANDO
        relogio.removeCallbacksAndMessages(null)
        ouvido?.stopListening()
        relogio.postDelayed({ enviar() }, 900)
    }

    private fun enviar() {
        if (fase != Fase.OUVINDO && fase != Fase.FECHANDO) return
        relogio.removeCallbacksAndMessages(null)
        val t = frase
        soltarMicrofone()
        if (t.isEmpty()) {
            falhou("Não ouvi nada.")
            return
        }
        fase = Fase.ANOTANDO
        titulo.text = "Anotando…"
        texto.text = t
        cancelar.visibility = View.GONE
        botao.visibility = View.GONE

        idFala = "fala_" + UUID.randomUUID().toString().replace("-", "")
        val fila = try {
            JSONObject(dados.getString("faladas", null) ?: "{}")
        } catch (_: JSONException) {
            JSONObject()
        }
        fila.put(
            idFala,
            JSONObject().put("aba", aba).put("texto", t).put("quando", System.currentTimeMillis()),
        )
        dados.registerOnSharedPreferenceChangeListener(this)
        dados.edit().putString("faladas", fila.toString()).commit()
        HomeWidgetBackgroundIntent.getBroadcast(this, Uri.parse("assistente://falada")).send()
        relogio.postDelayed({
            mostrarFim("Guardado", "$t\n\nSe não aparecer no widget, abra o app uma vez.", 4000)
        }, 15000)
    }

    override fun onSharedPreferenceChanged(p: SharedPreferences?, chave: String?) {
        if (chave != "resposta") return
        val r = try {
            JSONObject(dados.getString("resposta", null) ?: return)
        } catch (_: JSONException) {
            return
        }
        if (r.optString("id") != idFala) return
        runOnUiThread { respondeu(r) }
    }

    private fun respondeu(r: JSONObject) {
        if (fase != Fase.ANOTANDO) return
        val falta = r.optString("falta")
        if (falta.isEmpty()) {
            val detalhe = r.optString("detalhe")
            // A nota falada já fica aberta no widget.
            r.optString("nota").takeIf { it.isNotEmpty() }?.let {
                dados.edit().putString("nota_$widget", it).remove("pagina_$widget").commit()
                WidgetAssistente.redesenharTodos(this)
            }
            val aviso = detalhe.contains("⚠")
            mostrarFim(
                "✓ Adicionado",
                listOf(r.optString("titulo"), detalhe).filter { it.isNotEmpty() }.joinToString("\n"),
                if (aviso) 7000 else 2500,
            )
            return
        }
        relogio.removeCallbacksAndMessages(null)
        fase = Fase.FIM
        val dita = texto.text.toString()
        titulo.text = falta
        cancelar.visibility = View.VISIBLE
        botao.visibility = View.VISIBLE
        if (aba == "trabalhos") {
            botao.text = "Completar no app"
            botao.setOnClickListener {
                AcaoWidget.abrirNoApp(
                    this, Uri.parse("assistente://completar?aba=$aba&texto=${Uri.encode(dita)}"),
                )
                finish()
            }
        } else {
            botao.text = "Falar de novo"
            botao.setOnClickListener { comecar() }
        }
    }

    private fun mostrarFim(t: String, corpo: String, ms: Long) {
        relogio.removeCallbacksAndMessages(null)
        fase = Fase.FIM
        titulo.text = t
        texto.text = corpo
        relogio.postDelayed({ finish() }, ms)
    }

    private fun falhou(motivo: String) {
        relogio.removeCallbacksAndMessages(null)
        soltarMicrofone()
        fase = Fase.FIM
        titulo.text = "Não deu certo"
        texto.setTextColor(getColor(R.color.widget_texto))
        texto.text = motivo
        cancelar.visibility = View.VISIBLE
        botao.visibility = View.VISIBLE
        botao.text = "Tentar de novo"
        botao.setOnClickListener { recreate() }
    }

    private fun soltarMicrofone() {
        ouvido?.destroy()
        ouvido = null
    }

    /** Saiu da telinha: o microfone não pode continuar ligado. */
    override fun onStop() {
        super.onStop()
        if (!isChangingConfigurations) finish()
    }

    override fun onDestroy() {
        relogio.removeCallbacksAndMessages(null)
        soltarMicrofone()
        dados.unregisterOnSharedPreferenceChangeListener(this)
        super.onDestroy()
    }

    override fun onReadyForSpeech(b: Bundle?) {}
    override fun onBeginningOfSpeech() {}
    override fun onRmsChanged(v: Float) {}
    override fun onBufferReceived(b: ByteArray?) {}
    override fun onEndOfSpeech() {}
    override fun onEvent(tipo: Int, b: Bundle?) {}
}
