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
            val lista = uri.getQueryParameter("lista") ?: "tarefas"
            val feita = uri.getQueryParameter("v") == "true"
            val l = tudo.getJSONArray(lista)
            for (i in 0 until l.length()) {
                val t = l.getJSONObject(i)
                if (t.optString("id") == uri.getQueryParameter("id")) {
                    t.put("feita", feita)
                }
            }
            // Anotada aqui até o app gravar na nuvem (ver _gravarMarcadas).
            val marcadas = JSONObject(p.getString("marcadas", null) ?: "{}")
            val campo = if (lista == "mercado") "feito" else "feita"
            marcadas.put(uri.getQueryParameter("id") ?: return, JSONObject().put("campo", campo).put("v", feita))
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

    private fun abrirApp(uri: Uri) = abrirNoApp(this, uri)

    companion object {
        fun abrirNoApp(de: Activity, uri: Uri) {
            // "n" identifica o toque, para o app não repetir a ação ao ser reaberto.
            val comNumero = uri.buildUpon().appendQueryParameter("n", System.currentTimeMillis().toString()).build()
            de.startActivity(
                Intent(de, MainActivity::class.java)
                    .setAction(HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION)
                    .setData(comNumero)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }
    }
}
