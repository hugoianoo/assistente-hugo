package com.hugo.assistente_hugo

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONObject

/**
 * Recebe os toques do widget. Não tem tela: marca a tarefa ali mesmo
 * ou abre o app no lugar certo, e fecha.
 */
class AcaoWidget : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent.data?.let { if (it.host == "feita") marcar(it) else abrirApp(it) }
        finish()
    }

    private fun marcar(uri: Uri) {
        // Mostra na hora; a gravação na nuvem vai em segundo plano.
        val p = HomeWidgetPlugin.getData(this)
        try {
            val tudo = JSONObject(p.getString("conteudo", null) ?: return)
            val l = tudo.getJSONArray("tarefas")
            for (i in 0 until l.length()) {
                val t = l.getJSONObject(i)
                if (t.optString("id") == uri.getQueryParameter("id")) {
                    t.put("feita", uri.getQueryParameter("v") == "true")
                }
            }
            // Anotada aqui até o app gravar na nuvem (ver _gravarMarcadas).
            val marcadas = JSONObject(p.getString("marcadas", null) ?: "{}")
            marcadas.put(uri.getQueryParameter("id") ?: return, uri.getQueryParameter("v") == "true")
            p.edit()
                .putString("conteudo", tudo.toString())
                .putString("marcadas", marcadas.toString())
                .commit()
        } catch (_: org.json.JSONException) {
            return
        }
        WidgetAssistente.redesenharTodos(this)
        HomeWidgetBackgroundIntent.getBroadcast(this, uri).send()
    }

    private fun abrirApp(uri: Uri) {
        // "n" identifica o toque, para o app não repetir a ação ao ser reaberto.
        val comNumero = uri.buildUpon().appendQueryParameter("n", System.currentTimeMillis().toString()).build()
        startActivity(
            Intent(this, MainActivity::class.java)
                .setAction(HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION)
                .setData(comNumero)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }
}
