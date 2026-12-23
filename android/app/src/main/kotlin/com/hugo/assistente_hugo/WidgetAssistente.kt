package com.hugo.assistente_hugo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONException
import org.json.JSONObject

/**
 * Widget da tela inicial: abas Tarefas, Trabalhos, Notas e Mercado.
 * O conteúdo já vem pronto do Flutter (lib/widget_android.dart) no campo "conteudo".
 */
class WidgetAssistente : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == TROCAR_ABA) {
            val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0)
            val e = HomeWidgetPlugin.getData(context).edit()
            // "aba", "nota" (nota escolhida) ou "pagina" (setas das notas)
            for (chave in listOf("aba", "nota", "pagina")) {
                intent.data?.getQueryParameter(chave)?.let { e.putString("${chave}_$id", it) }
            }
            // Escolheu a nota: a página volta a acompanhar a escolhida.
            if (intent.data?.getQueryParameter("nota") != null) e.remove("pagina_$id")
            e.commit()
            desenhar(context, AppWidgetManager.getInstance(context), id)
            return
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) desenhar(context, appWidgetManager, id)
        // De tempos em tempos busca na nuvem o que mudou nos outros aparelhos.
        val ultima = widgetData.getString("atualizado", null)?.toLongOrNull() ?: 0
        if (System.currentTimeMillis() - ultima > 25 * 60 * 1000) {
            HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse("assistente://atualizar")).send()
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val e = HomeWidgetPlugin.getData(context).edit()
        for (id in appWidgetIds) e.remove("aba_$id").remove("nota_$id").remove("pagina_$id")
        e.apply()
        super.onDeleted(context, appWidgetIds)
    }

    companion object {
        private const val TROCAR_ABA = "com.hugo.assistente_hugo.TROCAR_ABA"

        fun abaDe(context: Context, id: Int): String =
            HomeWidgetPlugin.getData(context).getString("aba_$id", null) ?: "tarefas"

        fun notas(context: Context): List<JSONObject> = try {
            val l = JSONObject(HomeWidgetPlugin.getData(context).getString("conteudo", null) ?: "{}").optJSONArray("notas")
            if (l == null) emptyList() else List(l.length()) { l.getJSONObject(it) }
        } catch (_: JSONException) {
            emptyList()
        }

        /** Posição da nota aberta neste widget (a primeira, se ela sumiu). */
        fun notaAberta(context: Context, id: Int, notas: List<JSONObject>): Int {
            val escolhida = HomeWidgetPlugin.getData(context).getString("nota_$id", null)
            return notas.indexOfFirst { it.optString("id") == escolhida }.coerceAtLeast(0)
        }

        private fun trocar(context: Context, id: Int, chave: String, valor: String): PendingIntent =
            PendingIntent.getBroadcast(
                context, id,
                Intent(context, WidgetAssistente::class.java)
                    .setAction(TROCAR_ABA)
                    .setData(Uri.parse("assistente://aba?$chave=${Uri.encode(valor)}"))
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

        /** As notas em abas, como no computador: três por vez, com setas para as outras. */
        private fun abasDasNotas(context: Context, v: RemoteViews, id: Int, aba: String) {
            val notas = if (aba == "notas") notas(context) else emptyList()
            v.setViewVisibility(R.id.abas_notas, if (notas.isEmpty()) View.GONE else View.VISIBLE)
            if (notas.isEmpty()) return
            val aberta = notaAberta(context, id, notas)
            val vagas = listOf(R.id.nota1, R.id.nota2, R.id.nota3)
            val ultima = (notas.size - 1) / vagas.size
            val pagina = (HomeWidgetPlugin.getData(context).getString("pagina_$id", null)?.toIntOrNull()
                ?: (aberta / vagas.size)).coerceIn(0, ultima)
            for ((k, vaga) in vagas.withIndex()) {
                val i = pagina * vagas.size + k
                val nota = notas.getOrNull(i)
                v.setViewVisibility(vaga, if (nota == null) View.INVISIBLE else View.VISIBLE)
                if (nota == null) continue
                v.setTextViewText(vaga, nota.optString("titulo"))
                v.setInt(
                    vaga, "setBackgroundResource",
                    if (i == aberta) R.drawable.widget_nota_ativa else R.drawable.widget_nota,
                )
                v.setTextColor(vaga, context.getColor(if (i == aberta) R.color.widget_texto else R.color.widget_apagado))
                v.setOnClickPendingIntent(vaga, trocar(context, id, "nota", nota.optString("id")))
            }
            for ((seta, destino) in listOf(R.id.notas_antes to pagina - 1, R.id.notas_depois to pagina + 1)) {
                v.setViewVisibility(
                    seta,
                    if (ultima == 0) View.GONE else if (destino in 0..ultima) View.VISIBLE else View.INVISIBLE,
                )
                v.setOnClickPendingIntent(seta, trocar(context, id, "pagina", "$destino"))
            }
        }

        fun redesenharTodos(context: Context) {
            val m = AppWidgetManager.getInstance(context)
            for (id in m.getAppWidgetIds(ComponentName(context, WidgetAssistente::class.java))) {
                desenhar(context, m, id)
            }
        }

        private fun desenhar(context: Context, m: AppWidgetManager, id: Int) {
            val aba = abaDe(context, id)
            val v = RemoteViews(context.packageName, R.layout.widget_assistente)

            for ((nome, vista) in listOf(
                "tarefas" to R.id.aba_tarefas,
                "trabalhos" to R.id.aba_trabalhos,
                "notas" to R.id.aba_notas,
                "mercado" to R.id.aba_mercado,
            )) {
                val ativa = nome == aba
                v.setInt(vista, "setBackgroundResource", if (ativa) R.drawable.widget_aba else 0)
                v.setTextColor(vista, context.getColor(if (ativa) R.color.widget_texto else R.color.widget_apagado))
                v.setOnClickPendingIntent(vista, trocar(context, id, "aba", nome))
            }

            abasDasNotas(context, v, id, aba)

            val falar = Intent(context, FalaWidget::class.java).setData(Uri.parse("assistente://falar?aba=$aba&w=$id"))
            v.setOnClickPendingIntent(
                R.id.falar,
                PendingIntent.getActivity(
                    context, id, falar, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            val novo = Intent(context, AcaoWidget::class.java).setData(Uri.parse("assistente://novo?aba=$aba"))
            v.setOnClickPendingIntent(
                R.id.novo,
                PendingIntent.getActivity(
                    context, id, novo, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            val lista = Intent(context, ListaWidget::class.java).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
            lista.data = Uri.parse(lista.toUri(Intent.URI_INTENT_SCHEME))
            @Suppress("DEPRECATION")
            v.setRemoteAdapter(R.id.lista, lista)
            v.setEmptyView(R.id.lista, R.id.vazio)
            val temConta = HomeWidgetPlugin.getData(context).getString("conteudo", null) != null
            v.setTextViewText(
                R.id.vazio,
                when {
                    !temConta -> "Abra o Assistente e entre na sua conta."
                    aba == "trabalhos" -> "Nenhum trabalho marcado."
                    aba == "notas" -> "Nenhuma nota."
                    aba == "mercado" -> "A lista está vazia."
                    else -> "Nenhuma tarefa."
                },
            )
            v.setViewVisibility(R.id.novo, if (temConta) View.VISIBLE else View.INVISIBLE)
            v.setViewVisibility(R.id.falar, if (temConta) View.VISIBLE else View.INVISIBLE)
            val abrir = Intent(context, AcaoWidget::class.java).setData(Uri.parse("assistente://abrir?aba=$aba"))
            v.setOnClickPendingIntent(
                R.id.vazio,
                PendingIntent.getActivity(
                    context, id, abrir, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            // Cada linha completa este modelo com o que foi tocado (por isso é MUTABLE).
            v.setPendingIntentTemplate(
                R.id.lista,
                PendingIntent.getActivity(
                    context, id, Intent(context, AcaoWidget::class.java).setAction("linha"),
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        if (android.os.Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0,
                ),
            )

            m.updateAppWidget(id, v)
            @Suppress("DEPRECATION")
            m.notifyAppWidgetViewDataChanged(id, R.id.lista)
        }
    }
}
