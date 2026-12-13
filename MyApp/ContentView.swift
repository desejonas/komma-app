import SwiftUI
import WebKit
import UIKit
import Combine
import AVFoundation
import CoreHaptics

// KommaTest — casca nativa do Komma (v38).
// Carrega o site publicado dentro de uma WKWebView do próprio app.
// O que a moldura faz além de emoldurar:
//  1. Ponte de feedback tátil FORTE: a página pede vibração nos momentos
//     certos (toques, tap tempo, giro da roda de BPM, zona de afinado),
//     mas o iPhone ignora esses pedidos na web. Um script injetado traduz
//     cada pedido pra vibração real do aparelho, em intensidade cheia.
//  2. Barrinha nativa em Liquid Glass, embaixo da página, com os dois
//     modos (Diapasão / Metrônomo) comandando a página — peça de teste
//     pra ver e tocar o material de vidro. Os botões dela também vibram.
//  3. Sessão de áudio do app configurada pra tocar e captar ao mesmo
//     tempo (playAndRecord, saída pelo alto-falante): sem isso, quando
//     a captação do microfone entra, o iOS reconfigura o áudio por conta
//     própria e os tons da página saem cortados e com chiado.
//  4. A faixa da barrinha acompanha o tema do sistema: preta no escuro
//     e no cinza-azulado claro da página (#eef1f6) no claro — nada de
//     barra preta sobrando embaixo do app claro; o texto dos botões de
//     vidro também se adapta (branco no escuro, escuro no claro).
//  5. Ao ir pra segundo plano, a casca manda a página soltar o
//     microfone por completo (window.__kommaReleaseForExit): se o
//     processo morre segurando a captura, a próxima abertura a
//     encontra travada — a liberação tem que acontecer antes, com o
//     app ainda vivo. Ao voltar, um toque no diapasão liga de novo.
//     Na v7, o gancho é chamado já no .inactive (o alternador de apps
//     abre com o app ainda vivo — a página tem tempo de completar a
//     liberação) e a sessão de áudio é DESATIVADA no fundo e religada
//     na volta: trocar de app e voltar travava o microfone mesmo com
//     a liberação da v6, porque o processo segue vivo; fechar e abrir
//     funcionava justamente porque o processo morre.
//  6. Tela de abertura (v8, pedido do Jonas): o app nasce com a tela
//     toda preta e só a logo no centro, entrando e pulsando de leve,
//     até a página terminar de carregar — aí a abertura some num fade
//     e o app aparece inteiro de uma vez (antes a barrinha de vidro
//     renderizava primeiro e a página chegava depois). Um teto de 4 s
//     garante que a abertura nunca prende o app se a rede demorar.
//     Na v9, o tempo mínimo em cena subiu pra ~1,6 s: com 0,55 s mal
//     dava pra ver a entrada da logo (pedido do Jonas).
//  7. Reconstrução da página na volta (v10): se o gancho da página
//     confirma que soltou uma captura viva ao ir pra segundo plano,
//     ao voltar a casca RECONSTRÓI a web view com um process pool
//     novo — um processo de página novo, a mesma condição do fechar
//     e abrir que sempre funcionou. Sem captura viva (ex.: só o
//     metrônomo aberto), nada é reconstruído e a volta é instantânea.
//  8. Coração da abertura e háptica refeita (v12): a logo pulsa três
//     vezes como um coração (tum-tum a cada ~0,85 s) com a batida
//     háptica forte junto, e a abertura fica ~2,9 s pra caber as três
//     batidas. A ponte tátil virou motor CoreHaptics aquecido desde a
//     abertura e reaquecido a cada volta ao primeiro plano, com golpes
//     de intensidade e nitidez máximas e eco nos pedidos longos.
//  9. "Tudum" da abertura (v13, pedido do Jonas — quase tipo Netflix):
//     as três batidas de coração da v12 viraram DUAS — a primeira
//     rápida e curta, a última mais lenta e cheia, com corpo contínuo
//     ressoando — e a logo bate junto nos mesmos tempos. A abertura
//     voltou a ficar ~1,6 s.
//  10. Volta fluida (v14, pedido do Jonas): a reconstrução da página
//      na volta de outro app NÃO mostra mais a logo/abertura — a tela
//      antiga fica congelada enquanto a página nova carrega invisível
//      por cima, e um corte suave de 0,18 s entrega a nova. A abertura
//      com o tudum agora é só da abertura fria.
//  11. Barrinha maior e alinhada (v15, pedido do Jonas): os botões
//      Diapasão/Metrônomo ficaram mais gordinhos (fonte 17, respiro
//      vertical maior) e esticados até a largura dos cartões da
//      página; a letra virou branca (no claro, tinta escura — branca
//      sumiria no vidro claro) e só o ícone fica azul Komma.
//  12. Reparo (v16): a edição da v14 apagou sem querer a função do
//      tudum da abertura (comecarTudumDaAbertura) e o build quebrava
//      com "cannot find in scope" — função restaurada, sem nenhuma
//      outra mudança.
//  13. Barrinha colada no ritmo da página (v17, pedidos do Jonas):
//      (a) a distância entre os cartões e os botões do dock ficou
//      igual à dos demais vãos — a moldura somava 10 pt em cima da
//      margem inferior que a página já tem, e o vão dobrava; o
//      respiro de cima saiu. (b) O botão do modo ativo NÃO fica mais
//      todo azul: o vidro é idêntico nos dois estados.
//  14. Dock estilo Apple Music (v18, pedido do Jonas): UMA barra só
//      de vidro com as duas opções dentro, e a LENTE de seleção —
//      uma cápsula de vidro atrás da opção ativa — CAMINHA de um
//      lado pro outro com a distorção do Liquid Glass ao trocar de
//      modo (glassEffectID dentro do GlassEffectContainer + mola).
//      A lente é vidro neutro, sem tinta azul (o item 13 segue).
//  15. Lógica da lente refeita (v19, pedido do Jonas — "ainda não
//      tá padrão Apple"): no Apple Music a lente SEGUE O DEDO — dá
//      pra arrastar por cima da barra e ela acompanha com a
//      distorção, ESTICA no meio do caminho (mais larga entre as
//      duas opções) e encaixa na opção mais perto ao soltar, com
//      mola. A v18 só deslizava no toque, por glassEffectID. Agora
//      a posição é um progresso contínuo (0 = Diapasão, 1 =
//      Metrônomo) dirigido por toque, arrasto ou pela página, com
//      a largura da lente pulsando pelo seno do progresso e o
//      conteúdo da opção sob a lente levemente ampliado.
//  16. Arrasto centrado no dedo (v20, pedido do Jonas — ele testou
//      a barra de instrumento da página, v73, e pediu o dock
//      "assim também"): na v19 a lente se movia pelo DESLOCAMENTO
//      do dedo a partir do ponto inicial; agora, igual à página, a
//      lente fica CENTRADA no dedo durante o arrasto (posição
//      absoluta do toque dentro da barra), estica no meio do
//      caminho e encaixa na opção mais perto ao soltar.
//  17. Microfone na volta da tela de escolha + som no talo (v21,
//      pedidos do Jonas): o gesto afinador → K → escolha → afinador
//      seguia voltando com a captura muda mesmo depois de todos os
//      reparos dentro da página (v70–v72) — a captura mantida viva
//      pela página volta surda nessa passagem, e nenhum reparo no
//      mesmo processo a ressuscita. Agora a casca observa as trocas
//      de modo da página: quando ela ENTRA na tela de escolha depois
//      de já ter aberto um modo com captura, a página é reconstruída
//      com process pool novo POR BAIXO da própria tela de escolha
//      (a troca fluida do item 10 — a tela visível é a mesma, nada
//      pisca), de modo que o próximo toque no diapasão nasce num
//      processo limpo, a condição do fechar e abrir que sempre
//      funcionou. Uma reconstrução por permanência na escolha.
//      E a sessão de áudio agora força a saída pelo alto-falante
//      (overrideOutputAudioPort): com playAndRecord o iOS pode
//      entregar os tons da página pela rota de ligação, mais baixa
//      que a de mídia do site — a força bruta garante o alto-falante.
//  18. Lente que refrata de verdade (v22, pedido do Jonas — ele
//      mostrou a barra do Apple Music, com a lente distorcendo os
//      ícones ao passar por cima): a refração do Liquid Glass só
//      aparece quando o vidro passa SOBRE conteúdo. A lente do dock
//      ia ATRÁS da opção ativa, sobre o fundo chapado da barra —
//      vidro sem nada pra refratar. Agora a lente viaja POR CIMA do
//      conteúdo da barra (ícones e textos embaixo dela), com o vidro
//      no modo interativo, leve inchaço e sombra ao arrastar — a
//      "lupa" levanta da barra. Sem hit testing nela: os toques a
//      atravessam e chegam aos botões e ao gesto de arrasto. O
//      material é o Liquid Glass público do iOS 26 — não é recurso
//      exclusivo dos apps da Apple; o que faltava era a camada.
//  19. Correção da v22 + dock no idioma da página (v23, vereditos
//      do Jonas no aparelho): a lente POR CIMA não funcionou — o
//      vidro interativo nessa camada capturou os toques (o arrasto
//      morreu) e a cápsula saiu escura e opaca, escondendo o rótulo
//      debaixo dela. A lente VOLTOU ao fundo da barra, exatamente
//      como na v20 (arrasto centrado no dedo + toque, comportamento
//      que o Jonas aprovou): com a API pública, refração sobre os
//      próprios rótulos sem quebrar o toque não é alcançável — a
//      barra de abas do Apple Music é um componente privado. E os
//      rótulos do dock agora seguem o idioma da página (v77): a
//      casca lê window.__kommaDockLabels a cada segundo e troca
//      "Diapasão/Metrônomo" pela língua ativa do Komma.
//  20. Dock = a barra de abas do sistema (v24, pedido do Jonas —
//      "o mesmo funcionamento do dock do Muse, e estilo"): a barra
//      artesanal (BarraDeVidro, guardada no arquivo como reserva)
//      sai de cena e entra uma TabView de verdade do iOS 26 — a
//      mesma peça do Muse e do Apple Music: lente, refração,
//      arrasto e toque são do sistema. As abas comandam a página
//      pelos mesmos caminhos da ponte (irParaAfinador/
//      irParaMetronomo) e a seleção segue o modo que a página
//      reporta; na tela de escolha, fica a última aba (a barra do
//      sistema sempre tem uma ativa). Rótulos = os do idioma da
//      página (item 19). A geometria é a da Apple — os botões
//      "gordinhos" alinhados aos cartões (v15) se aposentam.
//  21. Correção de compilação da v24 (v25): a build do Jonas
//      (12/12 21:47) falhou com "Cannot find 'bridge' in scope" nos
//      rótulos lidos dentro do construtor novo `Tab` da TabView.
//      A v25 lê os rótulos em constantes locais antes da TabView e
//      usa a API clássica e consagrada (.tabItem + .tag), que no
//      iOS 26 renderiza a mesma barra de vidro do sistema.
//  22. A causa REAL dos erros (v26): na v23, os rótulos do dock
//      foram ligados como `bridge.rotulo...` dentro da BarraDeVidro
//      — que NÃO tem ponte; os dois erros eram essas duas linhas. A
//      v23 nunca foi compilada (o Run seguinte do Jonas já era a
//      v24) e a v25 mirou o lugar errado. Agora a BarraDeVidro
//      (reserva) tem os rótulos como propriedades próprias, com
//      "Diapasão"/"Metrônomo" de padrão.
//  23. Dock completo (v27): (a) terceira aba, Ajustes (engrenagem),
//      que abre a página de Ajustes da página (v86) por
//      __kommaOpenSettings; o modo "settings" entra na detecção
//      (a página o reporta por __kommaGetMode) e nos rótulos
//      (__kommaDockLabels.settings). (b) Os ícones de Diapasão e
//      Metrônomo do dock são os GLIFOS DO KOMMA (os mesmos dos
//      cartões da página), como imagens template (Diapasao/
//      Metronomo.imageset) — nada de SF Symbols nessas duas abas.
//      (c) A faixa branca sob o dock no modo claro some: a
//      aparência da barra fica transparente e quem pinta o fundo
//      é a cor da página (#eef1f6 no claro, preto no escuro).
//      (d) O tema manual da página (__kommaThemeChoice) vira
//      preferredColorScheme do app inteiro — dock, abertura e
//      fundos acompanham a escolha dos Ajustes.
//  24. A engrenagem do dock menor (v28, pedido do Jonas): o SF
//      Symbol gearshape renderiza maior e mais pesado que os
//      glifos do Komma; a aba de Ajustes passa a usar o símbolo
//      com configuração de 18 pt como imagem template, na mesma
//      proporção visual do diapasão e do metrônomo.
//  25. Armadilha da aba já selecionada (v29): depois de voltar
//      dos Ajustes para a tela de escolha pelo "k" da página, a
//      seleção do dock continuava em "settings" — tocar de novo
//      em Ajustes não mudava a seleção, o SwiftUI não disparava
//      comando nenhum e a aba parecia morta. Agora, quando o
//      modo reportado vira "choice" com a seleção em "settings",
//      a seleção volta (sem comandar a página) para a última aba
//      de modo (diapasão ou metrônomo), e o toque seguinte em
//      Ajustes volta a disparar.
//  26. Navegação do dock insistente + engrenagem chapada (v30,
//      pedidos do Jonas): (a) às vezes o toque no dock não levava
//      à página e ficava travado na tela atual — a chamada única
//      se perdia na carga/troca de webview, a mesma classe da
//      falha dos Ajustes. Agora cada comando de navegação vira
//      uma INTENÇÃO: a ponte reenvia o comando a cada segundo
//      até o modo reportado pela página ser o destino (máx. ~6
//      tentativas), e um toque novo substitui a intenção. (b) A
//      engrenagem do dock vira gearshape.fill — PREENCHIDA,
//      chapada, sem contorno — em 15 pt, hierarquicamente menor
//      que os glifos do diapasão e do metrônomo.
//  27. Canal de mensagens (v31, fase 1 da nova arquitetura,
//      aprovada pelo Jonas): a página (v93+) AVISA a moldura por
//      eventos (WKScriptMessageHandler "kommaEventos") — pronto,
//      modo, rótulos, tema e ajustes — em vez de ser consultada a
//      cada segundo. Com o canal ativo, a sondagem só roda quando
//      há uma intenção de navegação pendente (pra dirigi-la); sem
//      canal (página antiga), a sondagem de 1 s segue como reserva.
//      Os ajustes da página são ESPELHADOS em UserDefaults e
//      devolvidos à página (__kommaAplicarAjustes) quando ela
//      nasce sem ajustes salvos — o armazenamento da webview pode
//      ser apagado pelo sistema, o espelho não.
//  28. Dock de QUATRO botões (v31, pedido do Jonas): com 3 abas a
//      barra não alinhava as margens com os cartões da página;
//      a quarta aba é INÍCIO (casa preenchida, 15 pt, família da
//      engrenagem) — completa o mapa do app (Início, Diapasão,
//      Metrônomo, Ajustes) e resolve de vez a armadilha do item
//      25: na tela de escolha, a seleção repousa em Início. O
//      comando usa window.__kommaGoHome() (página v94+) com
//      reserva pros botões "k" atuais; o rótulo segue o idioma
//      pela chave "home" dos rótulos do dock.
//  29. Glifo do Início próprio (v32, referência do Jonas): a
//      casinha do dock é a silhueta chapada com a porta em arco
//      vazada (estilo do ícone inicial do Instagram), desenhada
//      como imagem template no Inicio.imageset — sai o house.fill
//      do SF Symbols.
//  30. O dock volta a ser a NOSSA barra de vidro (v33, Jonas):
//      a barra de abas do sistema (v24–v32) falhou no aparelho
//      dele na seleção e na troca de páginas — e não tem arrasto
//      nenhum: a seleção é do componente E da página ao mesmo
//      tempo, dois donos brigando. A BarraDeVidro volta com
//      QUATRO paradas (Início, Diapasão, Metrônomo, Ajustes) na
//      mecânica provada da v20: lente no fundo, centrada no dedo
//      durante o arrasto, estica no meio do caminho, encaixa na
//      parada mais próxima ao soltar; o modo da página move a
//      lente quando o dedo está fora. SÓ SÍMBOLOS, sem nomes
//      (o nome fica na acessibilidade): os quatro glifos são
//      imagens template de mesma altura ótica (~52 px @3x) —
//      casinha normalizada, engrenagem desenhada no Ajustes.
//      imageset; DockDoSistema e a TabView saem do arquivo.
//  31. A LENTE volta a ser visível nos dois temas (v34, Jonas):
//      na v33 ela era só vidro interativo sobre preenchimento
//      transparente, aninhada dentro do vidro da barra — no modo
//      claro ela sumia. Agora a cápsula tem presença própria:
//      tinta da cor do glifo (branco 16% no escuro, tinta 10% no
//      claro) + vidro regular (sem o interativo) + sombra suave
//      projetada. Posição, esticada e arrasto idênticos.
//  32. A LENTE OFICIAL, do jeito certo (v35, Jonas): ele quer a
//      lupa de Liquid Glass refratando de verdade. Na v22 ela foi
//      tentada como overlay DENTRO do vidro da barra e saiu uma
//      cápsula escura e opaca que matou o arrasto. Agora a lente
//      é uma camada ACIMA da barra, FORA do recipiente de vidro
//      dela: cápsula de vidro regular interativo sobre
//      preenchimento transparente, com allowsHitTesting(false) —
//      o toque atravessa e o arrasto/toques seguem na barra. A
//      tinta da v34 sai: quem desenha a lente é a refração.
//  33. A BARRA fica fosca e opaca (v36, Jonas): sem o vidro e sem
//      brilho — fundo sólido na cor dos cartões da página
//      (#181818 no escuro, branco no claro) com sombra suave. O
//      único vidro do dock é a lente, que refrata sobre a barra
//      fosca e amplia o glifo selecionado.
//  34. O DOCK OFICIAL DE VOLTA (v37, Jonas, em caixa alta): "o
//      dock oficial do kit Apple, vidro refratando, como tava
//      antes". A BarraDeVidro artesanal (v33–v36) sai de cena e
//      quem comanda é de novo a barra de abas do sistema
//      (DockDoSistema, a peça da v24–v32), com os quatro glifos
//      do Komma e SÓ os símbolos nas abas (o nome vive na
//      acessibilidade). A seleção usa a lógica da v31: repousa
//      em Início na tela de escolha, reposição programática não
//      comanda a página e os comandos são as intenções da ponte
//      (item 26), que reenviam até a página confirmar o modo.
//  35. O DOCK DEIXA DE BRIGAR COM O DEDO (v38, Jonas: "os
//      cliques não vão pra página certa, arrastar falha, troca
//      de página emperrando"): na v37, quando a SELEÇÃO apenas
//      seguia o modo reportado pela página (afinador, metrônomo
//      e ajustes), ela comandava a página de volta — só a
//      reposição da escolha levava o freio (suprimirComando).
//      O comando fantasma criava uma intenção pendente que
//      atropelava o toque seguinte. Na v38, TODA reposição
//      programática leva o freio: a seleção só reflete; quem
//      comanda é só o dedo. E a intenção pendente (item 26)
//      ganha validade de 2,5s: venceu, expira sem reenviar.

private enum KommaJS {
    static let detectarModo = """
    (function(){ if (window.__kommaGetMode) { var m = window.__kommaGetMode(); if (m) return m; }
    function vis(id){ var el=document.getElementById(id); if(!el) return false; var s=window.getComputedStyle(el); return s.display!=='none' && s.visibility!=='hidden'; }
    if (vis('metroScreen')) return 'metro'; if (vis('waitTunerBtn')) return 'choice'; return 'tuner'; })();
    """

    // Item 23: abre a página de Ajustes da página (v86).
    static let irParaAjustes = """
    (function(){ if (window.__kommaOpenSettings) window.__kommaOpenSettings(); })();
    """

    // Item 28: volta à tela de escolha (Início).
    static let irParaInicio = """
    (function(){ if (window.__kommaGetMode && window.__kommaGetMode() === 'choice') return;
    if (window.__kommaGoHome) { window.__kommaGoHome(); return; }
    var b = document.getElementById('brandKBtn') || document.getElementById('metroHomeBtn');
    if (b) b.click(); })();
    """

    // Item 23: o tema manual escolhido nos Ajustes da página.
    static let temaEscolha = """
    (function(){ return window.__kommaThemeChoice || ''; })();
    """

    static let irParaAfinador = """
    (function(){ function vis(id){ var el=document.getElementById(id); if(!el) return false; var s=window.getComputedStyle(el); return s.display!=='none' && s.visibility!=='hidden'; }
    if (vis('metroScreen')) { var f=document.getElementById('metroForkBtn'); if (f) f.click(); }
    else if (vis('waitTunerBtn')) { document.getElementById('waitTunerBtn').click(); } })();
    """

    static let irParaMetronomo = """
    (function(){ function vis(id){ var el=document.getElementById(id); if(!el) return false; var s=window.getComputedStyle(el); return s.display!=='none' && s.visibility!=='hidden'; }
    if (vis('metroScreen')) return;
    if (vis('modeMetroBtn')) { document.getElementById('modeMetroBtn').click(); }
    else if (vis('waitMetroBtn')) { document.getElementById('waitMetroBtn').click(); }
    else if (window.openMetronome) { openMetronome(); } })();
    """

    // Rótulos do dock no idioma ativo da página (item 19).
    static let rotulosDock = """
    (function(){ return window.__kommaDockLabels ? JSON.stringify(window.__kommaDockLabels) : ''; })();
    """

    // Troca o navigator.vibrate da página pela ponte nativa.
    static let ponteTatil = """
    (function(){ navigator.vibrate = function(pattern){ try { window.webkit.messageHandlers.kommaHaptics.postMessage(pattern == null ? 0 : pattern); } catch(e){} return true; }; })();
    """
}

// MARK: - Canal de eventos da página (item 27)

final class PonteEventos: NSObject, WKScriptMessageHandler {
    weak var ponte: KommaBridge?

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.name == "kommaEventos",
              let corpo = message.body as? [String: Any] else { return }
        ponte?.receberEvento(corpo)
    }
}

// MARK: - Ponte entre a página e o nativo

final class KommaBridge: ObservableObject {
    @Published var modoAtual: String = "choice"
    @Published var rotuloAfinador: String = "Diapasão"
    @Published var rotuloMetronomo: String = "Metrônomo"
    @Published var rotuloAjustes: String = "Ajustes"
    @Published var rotuloInicio: String = "Início"
    // Item 23: tema manual da página ("", "light" ou "dark").
    @Published var temaEscolha: String = ""

    var esquemaDeCor: ColorScheme? {
        if temaEscolha == "dark" { return .dark }
        if temaEscolha == "light" { return .light }
        return nil
    }
    @Published var paginaCarregada = false
    @Published var geracaoWebView = 0
    var precisaRecriarWebView = false
    // Item 17: reconstrução por baixo da tela de escolha.
    var jaAbriuModoComCaptura = false
    var reconstrucaoNestaEscolhaFeita = false
    weak var webView: WKWebView?
    let hatica = PonteTatil()
    // Item 27: canal de eventos da página.
    let eventos = PonteEventos()
    @Published var canalAtivo = false
    private var timer: Timer?

    init() {
        eventos.ponte = self
    }

    func comecarAObservar() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self, let webView = self.webView else { return }
            // Item 27: com o canal ativo e nenhuma intenção pendente,
            // a sondagem descansa — a página avisa sozinha.
            let sondarModo = !(self.canalAtivo && self.destinoPendente == nil)
            if sondarModo {
                webView.evaluateJavaScript(KommaJS.detectarModo) { [weak self] resultado, _ in
                    if let modo = resultado as? String {
                        DispatchQueue.main.async { self?.processarModo(modo) }
                    }
                }
            }
            // Item 19: os rótulos do dock seguem o idioma da página.
            if !self.canalAtivo {
            webView.evaluateJavaScript(KommaJS.rotulosDock) { [weak self] resultado, _ in
                guard let texto = resultado as? String, !texto.isEmpty,
                      let dados = texto.data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: dados) as? [String: String],
                      let a = obj["tuner"], let m = obj["metro"] else { return }
                DispatchQueue.main.async {
                    guard let self else { return }
                    if self.rotuloAfinador != a { self.rotuloAfinador = a }
                    if self.rotuloMetronomo != m { self.rotuloMetronomo = m }
                    if let s = obj["settings"], self.rotuloAjustes != s { self.rotuloAjustes = s }
                    if let h = obj["home"], self.rotuloInicio != h { self.rotuloInicio = h }
                }
            }
            // Item 23: o tema manual dos Ajustes comanda o app.
            webView.evaluateJavaScript(KommaJS.temaEscolha) { [weak self] resultado, _ in
                guard let tema = resultado as? String else { return }
                DispatchQueue.main.async {
                    guard let self else { return }
                    if self.temaEscolha != tema { self.temaEscolha = tema }
                }
            }
            }
        }
    }

    // O modo reportado — pela sondagem (reserva) ou pelo canal de
    // eventos (item 27) — passa sempre por aqui.
    func processarModo(_ modo: String) {
        if modoAtual != modo { modoAtual = modo }
        // Item 17: entrou num modo com captura — a próxima ida à
        // escolha rearma a reconstrução.
        if modo == "tuner" || modo == "metro" {
            jaAbriuModoComCaptura = true
            reconstrucaoNestaEscolhaFeita = false
        }
        // Item 17: chegou à escolha com captura já usada —
        // reconstrói a página por baixo da própria escolha, uma
        // vez por permanência.
        if modo == "choice" && jaAbriuModoComCaptura && !reconstrucaoNestaEscolhaFeita {
            reconstrucaoNestaEscolhaFeita = true
            geracaoWebView += 1
        }
        // Item 26: intenção de navegação pendente — reenvia o
        // comando até o modo ser o destino.
        if let destino = destinoPendente {
            if destino == modo {
                destinoPendente = nil
                destinoPendenteEm = nil
            } else if let desde = destinoPendenteEm, Date().timeIntervalSince(desde) > 2.5 {
                // Item 35 (v38): intenção vencida expira sem
                // reenviar — uma intenção velha não pode mais
                // atropelar o toque seguinte do Jonas.
                destinoPendente = nil
                destinoPendenteEm = nil
            } else if tentativasDestino < 6 {
                tentativasDestino += 1
                executarNavegacao(para: destino)
            } else {
                destinoPendente = nil
                destinoPendenteEm = nil
            }
        }
    }

    // Item 27: eventos que a página posta pelo canal.
    func receberEvento(_ corpo: [String: Any]) {
        guard let tipo = corpo["tipo"] as? String else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if !self.canalAtivo { self.canalAtivo = true }
            switch tipo {
            case "modo":
                if let modo = corpo["modo"] as? String { self.processarModo(modo) }
            case "rotulos":
                if let a = corpo["tuner"] as? String, self.rotuloAfinador != a { self.rotuloAfinador = a }
                if let m = corpo["metro"] as? String, self.rotuloMetronomo != m { self.rotuloMetronomo = m }
                if let s = corpo["settings"] as? String, self.rotuloAjustes != s { self.rotuloAjustes = s }
                if let h = corpo["home"] as? String, self.rotuloInicio != h { self.rotuloInicio = h }
            case "tema":
                let tema = (corpo["tema"] as? String) ?? ""
                if self.temaEscolha != tema { self.temaEscolha = tema }
            case "ajustes":
                if let ajustes = corpo["ajustes"] as? [String: Any] { self.salvarEspelhoDeAjustes(ajustes) }
            case "pronto":
                if let ajustes = corpo["ajustes"] as? [String: Any] { self.salvarEspelhoDeAjustes(ajustes) }
                let tinha = (corpo["tinhaSalvo"] as? Bool) ?? true
                if !tinha { self.restaurarAjustesSeHouver() }
            default:
                break
            }
        }
    }

    // Item 27: o espelho dos ajustes, fora da webview.
    private func salvarEspelhoDeAjustes(_ ajustes: [String: Any]) {
        if let dados = try? JSONSerialization.data(withJSONObject: ajustes),
           let texto = String(data: dados, encoding: .utf8) {
            UserDefaults.standard.set(texto, forKey: "kommaAjustesEspelho")
        }
    }

    private func restaurarAjustesSeHouver() {
        guard let texto = UserDefaults.standard.string(forKey: "kommaAjustesEspelho") else { return }
        webView?.evaluateJavaScript("window.__kommaAplicarAjustes && window.__kommaAplicarAjustes(\(texto));")
    }

    // Item 26: intenção de navegação do dock, reenviada até valer.
    private var destinoPendente: String? = nil
    private var tentativasDestino: Int = 0
    // Item 35 (v38): carimbo da intenção — ela vale por 2,5s.
    private var destinoPendenteEm: Date? = nil

    private func executarNavegacao(para destino: String) {
        switch destino {
        case "metro": webView?.evaluateJavaScript(KommaJS.irParaMetronomo)
        case "settings": webView?.evaluateJavaScript(KommaJS.irParaAjustes)
        case "choice": webView?.evaluateJavaScript(KommaJS.irParaInicio)
        default: webView?.evaluateJavaScript(KommaJS.irParaAfinador)
        }
    }

    private func navegar(para destino: String) {
        destinoPendente = destino
        tentativasDestino = 0
        destinoPendenteEm = Date()
        executarNavegacao(para: destino)
    }

    func irParaAfinador() { navegar(para: "tuner") }
    func irParaMetronomo() { navegar(para: "metro") }
    func irParaAjustes() { navegar(para: "settings") }
    func irParaInicio() { navegar(para: "choice") }

    // Manda a página soltar o microfone por completo (ver o item 5 do
    // cabeçalho): o app nunca pode morrer segurando a captura. Se a
    // página confirma que soltou uma captura viva, a volta de segundo
    // plano reconstrói a página do zero (item 7).
    func soltarMicrofonePraSaida() {
        webView?.evaluateJavaScript("window.__kommaReleaseForExit ? window.__kommaReleaseForExit() : false") { [weak self] resultado, _ in
            if let soltou = resultado as? Bool, soltou {
                self?.precisaRecriarWebView = true
            }
        }
    }
}

// Recebe os pedidos de vibração da página e dispara a háptica de verdade.
// (v12) Motor CoreHaptics ligado e AQUECIDO desde a abertura do app e
// reaquecido a cada volta ao primeiro plano — é o que mata o atraso e as
// falhas do primeiro toque (antes os geradores só acordavam no primeiro
// pedido, e às vezes nem isso). E tudo BEM mais forte (pedido do Jonas:
// "bem forte, bem forte mesmo"): cada pedido vira um transiente de
// intensidade e nitidez máximas, e os pedidos longos ganham um segundo
// golpe logo atrás — a soma dos dois é o que o corpo lê como "mais
// forte". Se o CoreHaptics faltar, cai pros geradores de impacto (o
// pesado, sempre preparado). A página pede em milissegundos: o tique do
// dial (7 ms), os botões (10–12 ms), o tap tempo e a zona de afinado
// (15–25 ms) e o padrão duplo de "cravou no centro" ([18, 45, 18]).
final class PonteTatil: NSObject, WKScriptMessageHandler {
    private var motor: CHHapticEngine?
    private var motorPronto = false
    private let pesado = UIImpactFeedbackGenerator(style: .heavy)
    private let medio = UIImpactFeedbackGenerator(style: .medium)

    override init() {
        super.init()
        aquecer()
    }

    // Liga (ou religa) o motor e prepara os geradores de reserva.
    func aquecer() {
        pesado.prepare()
        medio.prepare()
        if motor == nil {
            do {
                motor = try CHHapticEngine()
                motor?.resetHandler = { [weak self] in
                    try? self?.motor?.start()
                    self?.motorPronto = true
                }
                motor?.stoppedHandler = { [weak self] _ in
                    self?.motorPronto = false
                }
            } catch {
                motor = nil
            }
        }
        if let motor {
            do {
                try motor.start()
                motorPronto = true
            } catch {
                motorPronto = false
            }
        }
    }

    // Um golpe háptico. Com eco, um segundo golpe um pouco mais fraco
    // vem 60 ms depois.
    private func golpe(intensidade: Float, eco: Bool) {
        if motorPronto, let motor {
            var eventos = [CHHapticEvent(eventType: .hapticTransient,
                                         parameters: [
                                            CHHapticEventParameter(parameterID: .hapticIntensity, value: intensidade),
                                            CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                                         ],
                                         relativeTime: 0)]
            if eco {
                eventos.append(CHHapticEvent(eventType: .hapticTransient,
                                             parameters: [
                                                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensidade * 0.85),
                                                CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                                             ],
                                             relativeTime: 0.06))
            }
            if let padrao = try? CHHapticPattern(events: eventos, parameters: []),
               let jogador = try? motor.makePlayer(with: padrao) {
                try? jogador.start(atTime: CHHapticTimeImmediate)
                return
            }
        }
        pesado.impactOccurred(intensity: CGFloat(intensidade))
        pesado.prepare()
        if eco {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                self?.pesado.impactOccurred(intensity: CGFloat(intensidade) * 0.85)
                self?.pesado.prepare()
            }
        }
    }

    // O "tudum" da abertura (v13, pedido do Jonas — quase tipo
    // Netflix): só DUAS batidas. A primeira é rápida e curta; a última
    // é mais lenta e cheia — um golpe forte com um corpo contínuo curto
    // atrás, que é o que dá a sensação de "dum" ressoando. Um padrão
    // só, com os tempos dentro dele, pra logo bater junto.
    func tudum() {
        if motorPronto, let motor {
            let eventos: [CHHapticEvent] = [
                CHHapticEvent(eventType: .hapticTransient,
                              parameters: [
                                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.9),
                                CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                              ],
                              relativeTime: 0),
                CHHapticEvent(eventType: .hapticTransient,
                              parameters: [
                                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9)
                              ],
                              relativeTime: 0.30),
                CHHapticEvent(eventType: .hapticContinuous,
                              parameters: [
                                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.7),
                                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.55)
                              ],
                              relativeTime: 0.30,
                              duration: 0.32)
            ]
            if let padrao = try? CHHapticPattern(events: eventos, parameters: []),
               let jogador = try? motor.makePlayer(with: padrao) {
                try? jogador.start(atTime: CHHapticTimeImmediate)
                return
            }
        }
        pesado.impactOccurred(intensity: 0.9)
        pesado.prepare()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) { [weak self] in
            self?.pesado.impactOccurred(intensity: 1.0)
            self?.pesado.prepare()
        }
    }

    // Toque forte pros botões nativos da barrinha de vidro.
    func toqueForte() {
        DispatchQueue.main.async { [weak self] in self?.golpe(intensidade: 1.0, eco: true) }
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.name == "kommaHaptics" else { return }

        // Padrão em lista: toque duplo (ex.: [18, 45, 18] = vibra, pausa, vibra).
        if let lista = message.body as? [NSNumber], lista.count >= 3 {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.golpe(intensidade: 1.0, eco: false)
                let espera = Double(lista[0].intValue + lista[1].intValue) / 1000.0
                DispatchQueue.main.asyncAfter(deadline: .now() + espera) { [weak self] in
                    self?.golpe(intensidade: 1.0, eco: false)
                }
            }
            return
        }

        var ms = 0
        if let numero = message.body as? NSNumber {
            ms = numero.intValue
        } else if let lista = message.body as? [NSNumber], let primeiro = lista.first {
            ms = primeiro.intValue
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            switch ms {
            case 0:
                break
            case 1...8:
                // O tique do dial: firme, mas ainda um tique.
                self.golpe(intensidade: 0.85, eco: false)
            case 9...13:
                self.golpe(intensidade: 1.0, eco: false)
            default:
                self.golpe(intensidade: 1.0, eco: true)
            }
        }
    }
}

// MARK: - Tela

struct ContentView: View {
    @StateObject private var bridge = KommaBridge()
    @State private var splashVisivel = true
    @State private var splashEntrada = false
    @State private var splashEscala: CGFloat = 0.82
    @State private var splashInicio = Date()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            (colorScheme == .dark ? Color.black : Color(red: 0.933, green: 0.945, blue: 0.965))
                .ignoresSafeArea()
            VStack(spacing: 0) {
                KommaWebView(bridge: bridge, geracao: bridge.geracaoWebView)
                    .ignoresSafeArea(edges: .top)
                DockDoSistema(bridge: bridge)
                    .padding(.bottom, 6)
            }
            if splashVisivel {
                TelaDeAbertura(entrada: splashEntrada, escala: splashEscala)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        // Item 23: o tema manual dos Ajustes vale pro app inteiro.
        .preferredColorScheme(bridge.esquemaDeCor)
        .onAppear {
            configurarSessaoDeAudio()
            bridge.comecarAObservar()
            withAnimation(.easeOut(duration: 0.45)) { splashEntrada = true; splashEscala = 1.0 }
            bridge.hatica.aquecer()
            comecarTudumDaAbertura()
            // Teto de segurança: a abertura nunca prende o app.
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { fecharSplash() }
        }
        .onChange(of: bridge.paginaCarregada) { _, carregada in
            if carregada {
                // A logo fica ~1,6 s em cena: a entrada e o tudum
                // da abertura (duas batidas) cabem inteiros.
                let decorrido = Date().timeIntervalSince(splashInicio)
                let espera = max(0.35, 1.6 - decorrido)
                DispatchQueue.main.asyncAfter(deadline: .now() + espera) { fecharSplash() }
            }
        }
        .onChange(of: scenePhase) { _, fase in
            switch fase {
            case .inactive:
                bridge.soltarMicrofonePraSaida()
            case .background:
                bridge.soltarMicrofonePraSaida()
                desativarSessaoDeAudio()
            case .active:
                bridge.hatica.aquecer()
                configurarSessaoDeAudio()
                if bridge.precisaRecriarWebView {
                    bridge.precisaRecriarWebView = false
                    recarregarPaginaDoZero()
                }
            default:
                break
            }
        }
    }

    // Uma sessão só, estável, pra tocar e captar: é o que impede o iOS de
    // reconfigurar o áudio no meio de um tom quando o microfone entra.
    // Roda fora da thread principal: ativar a sessão pode demorar um
    // instante, e o Xcode alerta ("AVAudioSession Hang Risk") se isso
    // for feito na thread da interface.
    private func configurarSessaoDeAudio() {
        DispatchQueue.global(qos: .userInitiated).async {
            let sessao = AVAudioSession.sharedInstance()
            try? sessao.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try? sessao.setActive(true)
            // Item 17: força o alto-falante — sem isso o playAndRecord
            // pode entregar os tons pela rota de ligação, mais baixa.
            try? sessao.overrideOutputAudioPort(.speaker)
        }
    }

    // Reconstrói a página com processo novo (item 7 do cabeçalho):
    // a troca é fluida (item 10) — nada de tela de abertura nas
    // voltas; a web view nova entra por cima da antiga quando está
    // pronta (ver KommaWebView.Coordinator.iniciarTroca).
    private func recarregarPaginaDoZero() {
        bridge.geracaoWebView += 1
    }

    // O "tudum" da abertura (item 9): duas batidas — a primeira
    // rápida e curta, a última mais lenta e cheia — e a logo bate
    // junto nos mesmos tempos.
    private func comecarTudumDaAbertura() {
        // A primeira batida dispara junto com o motor háptico.
        bridge.hatica.tudum()
        // A logo acompanha: impulso rápido na primeira batida…
        withAnimation(.easeOut(duration: 0.12)) { splashEscala = 1.07 }
        // …e o inchaço maior e mais lento da última, que assenta devagar.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            withAnimation(.easeInOut(duration: 0.22)) { splashEscala = 1.14 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                withAnimation(.easeOut(duration: 0.40)) { splashEscala = 1.0 }
            }
        }
    }

    private func fecharSplash() {
        guard splashVisivel else { return }
        withAnimation(.easeOut(duration: 0.4)) { splashVisivel = false }
    }

    // Desligar a sessão no fundo força o sistema a desmontar a rota de
    // captura; religar na volta (configurarSessaoDeAudio) a monta do zero.
    private func desativarSessaoDeAudio() {
        DispatchQueue.global(qos: .userInitiated).async {
            try? AVAudioSession.sharedInstance().setActive(false)
        }
    }
}

// A tela de abertura: preto total e a logo no centro, entrando e
// pulsando de leve enquanto a página carrega. A imagem da logo é o
// quadrado preto com o k azul — sobre o preto, o quadrado some e só
// o k aparece.
struct TelaDeAbertura: View {
    let entrada: Bool
    let escala: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            (colorScheme == .dark ? Color.black : Color(red: 0.933, green: 0.945, blue: 0.965))
                .ignoresSafeArea()
            Image(colorScheme == .dark ? "KommaLogo" : "KommaLogoClaro")
                .resizable()
                .scaledToFit()
                .frame(width: 132, height: 132)
                .scaleEffect(escala)
                .opacity(entrada ? 1 : 0)
                .animation(.easeOut(duration: 0.45), value: entrada)
        }
    }
}

// A barrinha de Liquid Glass: UMA barra só, estilo Apple Music —
// a lente de vidro SEGUE O DEDO, estica no meio do caminho e
// encaixa com mola na opção escolhida (itens 14 e 15 do cabeçalho).
// Item 20 (v24): o dock com a barra de abas do sistema (TabView do
// iOS 26) — a mesma peça do dock do Muse. O conteúdo das abas é
// transparente e sem toque: quem ocupa a tela é a página, que mora
// fora da TabView; a barra só comanda e reflete o modo.
// O dock OFICIAL do sistema (restaurado na v37, item 34): a barra
// de abas do iOS 26 (TabView) — a mesma peça do Muse e do Apple
// Music, com a lente de vidro oficial refratando. O conteúdo das
// abas é transparente e sem toque: quem ocupa a tela é a página,
// que mora fora da TabView; a barra só comanda e reflete o modo.
// Sem nomes nas abas: só os glifos do Komma, com o nome na
// acessibilidade. Lógica de seleção = a da v31.
struct DockDoSistema: View {
    @ObservedObject var bridge: KommaBridge
    @State private var selecao: String = "home"
    // O freio que impede a reposição programática da seleção de
    // comandar a página (item 25).
    @State private var suprimirComando: Bool = false

    init(bridge: KommaBridge) {
        self.bridge = bridge
        // A área da barra fica transparente — quem pinta o fundo é
        // a cor da página (some a faixa branca do claro).
        let aparencia = UITabBarAppearance()
        aparencia.configureWithTransparentBackground()
        UITabBar.appearance().standardAppearance = aparencia
        UITabBar.appearance().scrollEdgeAppearance = aparencia
    }

    var body: some View {
        let rotuloInicio = bridge.rotuloInicio
        let rotuloAfinador = bridge.rotuloAfinador
        let rotuloMetronomo = bridge.rotuloMetronomo
        let rotuloAjustes = bridge.rotuloAjustes
        return TabView(selection: $selecao) {
            Color.clear.allowsHitTesting(false)
                .tabItem { Image("Inicio").accessibilityLabel(rotuloInicio) }
                .tag("home")
            Color.clear.allowsHitTesting(false)
                .tabItem { Image("Diapasao").accessibilityLabel(rotuloAfinador) }
                .tag("tuner")
            Color.clear.allowsHitTesting(false)
                .tabItem { Image("Metronomo").accessibilityLabel(rotuloMetronomo) }
                .tag("metro")
            Color.clear.allowsHitTesting(false)
                .tabItem { Image("Ajustes").accessibilityLabel(rotuloAjustes) }
                .tag("settings")
        }
        .frame(height: 84)
        .tint(Color(red: 0.09, green: 0.47, blue: 0.95))
        .onAppear {
            // Item 35 (v38): a reposição daqui é programática —
            // reflete o modo, nunca comanda a página.
            let alvo = bridge.modoAtual == "metro" ? "metro"
                : bridge.modoAtual == "settings" ? "settings"
                : bridge.modoAtual == "tuner" ? "tuner" : "home"
            if selecao != alvo { suprimirComando = true; selecao = alvo }
        }
        .onChange(of: selecao) { _, novo in
            // Reposição programática não comanda a página.
            if suprimirComando { suprimirComando = false; return }
            // Só comanda quando a troca veio do dedo: quando a
            // seleção apenas seguiu o modo da página, o destino já
            // é o modo e nada acontece.
            let destino = (novo == "home") ? "choice" : novo
            guard destino != bridge.modoAtual else { return }
            bridge.hatica.toqueForte()
            if novo == "metro" { bridge.irParaMetronomo() }
            else if novo == "settings" { bridge.irParaAjustes() }
            else if novo == "home" { bridge.irParaInicio() }
            else { bridge.irParaAfinador() }
        }
        .onChange(of: bridge.modoAtual) { _, modo in
            // Item 35 (v38): TODA reposição que segue o modo é
            // programática e leva o freio — antes só a da escolha
            // levava, e as outras (afinador, metrônomo, ajustes)
            // disparavam um comando fantasma que brigava com o
            // toque seguinte: era o "clique vai pra página
            // errada" e a troca emperrada.
            if modo == "tuner" && selecao != "tuner" { suprimirComando = true; selecao = "tuner" }
            if modo == "metro" && selecao != "metro" { suprimirComando = true; selecao = "metro" }
            if modo == "settings" && selecao != "settings" { suprimirComando = true; selecao = "settings" }
            // Na tela de escolha, a seleção repousa em Início —
            // sem comandar a página.
            if modo == "choice" && selecao != "home" {
                suprimirComando = true
                selecao = "home"
            }
        }
    }
}

struct BarraDeVidro: View {
    let bridge: KommaBridge
    @Environment(\.colorScheme) private var colorScheme

    // Posição contínua da lente: 0 = Início, 1 = Diapasão,
    // 2 = Metrônomo, 3 = Ajustes (item 30).
    @State private var progresso: CGFloat = 0
    @State private var arrastando = false
    @State private var larguraOpcao: CGFloat = 1

    private var corDoGlifo: Color {
        colorScheme == .dark ? .white : Color(red: 0.11, green: 0.11, blue: 0.12)
    }

    private var alvo: CGFloat {
        switch bridge.modoAtual {
        case "tuner": return 1
        case "metro": return 2
        case "settings": return 3
        default: return 0
        }
    }

    // A lente estica no meio do caminho entre duas paradas.
    private var estica: CGFloat {
        sin(.pi * abs(progresso - progresso.rounded()))
    }

    private func irPara(_ indice: Int) {
        switch indice {
        case 0: bridge.irParaInicio()
        case 1: bridge.irParaAfinador()
        case 2: bridge.irParaMetronomo()
        default: bridge.irParaAjustes()
        }
    }

    var body: some View {
        GlassEffectContainer(spacing: 0) {
            HStack(spacing: 0) {
                botao(imagem: "Inicio", rotulo: bridge.rotuloInicio, indice: 0)
                botao(imagem: "Diapasao", rotulo: bridge.rotuloAfinador, indice: 1)
                botao(imagem: "Metronomo", rotulo: bridge.rotuloMetronomo, indice: 2)
                botao(imagem: "Ajustes", rotulo: bridge.rotuloAjustes, indice: 3)
            }
            .padding(4)
            .background {
                // Barra fosca e opaca (item 33): a cor dos cartões
                // da página, sem vidro e sem brilho.
                Capsule()
                    .fill(colorScheme == .dark ? Color(red: 0.094, green: 0.094, blue: 0.094) : .white)
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.15), radius: 10, y: 3)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .local)
                    .onChanged { valor in
                        arrastando = true
                        // A lente fica CENTRADA no dedo: posição
                        // absoluta do toque dentro da barra.
                        progresso = min(3, max(0, (valor.location.x - 4 - larguraOpcao / 2) / larguraOpcao))
                    }
                    .onEnded { _ in
                        arrastando = false
                        let destino = progresso.rounded()
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                            progresso = destino
                        }
                        irPara(Int(destino))
                    }
            )
        }
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { larguraOpcao = (geo.size.width - 8) / 4 }
                    .onChange(of: geo.size.width) { _, nova in larguraOpcao = (nova - 8) / 4 }
            }
        }
        .overlay(alignment: .leading) {
            // A lente oficial (item 32): vidro de verdade ACIMA da
            // barra, refratando os glifos que passam por baixo dela.
            // Não recebe toque: o arrasto e os toques são da barra.
            let largLente = larguraOpcao * (1 + 0.22 * estica)
            Capsule()
                .fill(.clear)
                .frame(width: largLente, height: 47)
                .glassEffect(.regular.interactive(), in: .capsule)
                .offset(x: 4 + progresso * larguraOpcao - (largLente - larguraOpcao) / 2)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 16)
        .onAppear { progresso = alvo }
        .onChange(of: bridge.modoAtual) { _, _ in
            if !arrastando {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                    progresso = alvo
                }
            }
        }
    }

    private func botao(imagem: String, rotulo: String, indice: CGFloat) -> some View {
        // Só o símbolo (item 30); o conteúdo sob a lente amplia um
        // tiquinho (a "lupa"). O nome fica na acessibilidade.
        let proximidade = 1 - min(1, abs(progresso - indice))
        return Button(action: {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                progresso = indice
            }
            irPara(Int(indice))
        }) {
            Image(imagem)
                .renderingMode(.template)
                .foregroundStyle(corDoGlifo)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .scaleEffect(1 + 0.07 * proximidade)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(rotulo)
    }
}

// MARK: - A página dentro do app

struct KommaWebView: UIViewRepresentable {
    let bridge: KommaBridge
    let geracao: Int

    func makeUIView(context: Context) -> UIView {
        let conteiner = UIView()
        conteiner.backgroundColor = .black
        context.coordinator.conteiner = conteiner
        let webView = context.coordinator.novaWebView()
        webView.frame = conteiner.bounds
        conteiner.addSubview(webView)
        context.coordinator.webViewAtual = webView
        context.coordinator.geracaoAplicada = geracao
        bridge.webView = webView
        if let url = URL(string: "https://desejonas.github.io/komma/") {
            webView.load(URLRequest(url: url))
        }
        return conteiner
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        // Nova geração = reconstruir a página (item 7), mas sem tela
        // de abertura: é a troca fluida do item 10.
        if context.coordinator.geracaoAplicada != geracao {
            context.coordinator.geracaoAplicada = geracao
            context.coordinator.iniciarTroca()
        }
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.webViewAtual?.stopLoading()
        coordinator.webViewNova?.stopLoading()
        coordinator.webViewAtual?.configuration.userContentController.removeScriptMessageHandler(forName: "kommaHaptics")
        coordinator.webViewAtual?.configuration.userContentController.removeScriptMessageHandler(forName: "kommaEventos")
        coordinator.webViewNova?.configuration.userContentController.removeScriptMessageHandler(forName: "kommaHaptics")
        coordinator.webViewNova?.configuration.userContentController.removeScriptMessageHandler(forName: "kommaEventos")
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(bridge: bridge)
    }

    class Coordinator: NSObject, WKUIDelegate, WKNavigationDelegate {
        let bridge: KommaBridge
        weak var conteiner: UIView?
        var webViewAtual: WKWebView?
        var webViewNova: WKWebView?
        var geracaoAplicada = 0
        private var trocaTimer: Timer?

        init(bridge: KommaBridge) {
            self.bridge = bridge
        }

        // Toda web view nasce assim: processo novo, ponte do tátil
        // injetada, delegados no coordenador.
        func novaWebView() -> WKWebView {
            let config = WKWebViewConfiguration()
            config.processPool = WKProcessPool()
            config.allowsInlineMediaPlayback = true
            config.mediaTypesRequiringUserActionForPlayback = []

            let script = WKUserScript(source: KommaJS.ponteTatil,
                                      injectionTime: .atDocumentStart,
                                      forMainFrameOnly: false)
            config.userContentController.addUserScript(script)
            config.userContentController.add(bridge.hatica, name: "kommaHaptics")
            config.userContentController.add(bridge.eventos, name: "kommaEventos")

            let webView = WKWebView(frame: .zero, configuration: config)
            webView.uiDelegate = self
            webView.navigationDelegate = self
            webView.scrollView.bounces = false
            webView.isOpaque = false
            webView.backgroundColor = .black
            webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            return webView
        }

        // Troca fluida (item 10): a página nova carrega invisível por
        // cima da antiga — que fica congelada na tela, como se nada
        // tivesse acontecido — e, quando está pronta, entra num corte
        // suave de 0,18 s. Sem logo, sem tela de abertura.
        func iniciarTroca() {
            guard let conteiner, webViewNova == nil else { return }
            let nova = novaWebView()
            nova.frame = conteiner.bounds
            nova.alpha = 0
            conteiner.addSubview(nova)
            webViewNova = nova
            if let url = URL(string: "https://desejonas.github.io/komma/") {
                nova.load(URLRequest(url: url))
            }
            // Rede de segurança: se o carregamento emperrar, a troca
            // acontece mesmo assim em 6 s.
            trocaTimer?.invalidate()
            trocaTimer = Timer.scheduledTimer(withTimeInterval: 6, repeats: false) { [weak self] _ in
                self?.concluirTroca()
            }
        }

        private func concluirTroca() {
            guard let nova = webViewNova else { return }
            trocaTimer?.invalidate()
            trocaTimer = nil
            let antiga = webViewAtual
            webViewAtual = nova
            webViewNova = nil
            bridge.webView = nova
            if !bridge.paginaCarregada { bridge.paginaCarregada = true }
            UIView.animate(withDuration: 0.18, animations: {
                nova.alpha = 1
            }, completion: { _ in
                antiga?.stopLoading()
                antiga?.configuration.userContentController.removeScriptMessageHandler(forName: "kommaHaptics")
                antiga?.configuration.userContentController.removeScriptMessageHandler(forName: "kommaEventos")
                antiga?.removeFromSuperview()
            })
        }

        private func descartarNova() {
            trocaTimer?.invalidate()
            trocaTimer = nil
            webViewNova?.stopLoading()
            webViewNova?.configuration.userContentController.removeScriptMessageHandler(forName: "kommaHaptics")
            webViewNova?.configuration.userContentController.removeScriptMessageHandler(forName: "kommaEventos")
            webViewNova?.removeFromSuperview()
            webViewNova = nil
        }

        // Página pronta (ou falhou): a tela de abertura pode sair.
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if webView === webViewNova {
                concluirTroca()
                return
            }
            let bridge = self.bridge
            DispatchQueue.main.async {
                if !bridge.paginaCarregada { bridge.paginaCarregada = true }
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            if webView === webViewNova {
                // A nova não carregou: fica com a antiga, que ao menos
                // mostra a última tela.
                descartarNova()
                return
            }
            let bridge = self.bridge
            DispatchQueue.main.async {
                if !bridge.paginaCarregada { bridge.paginaCarregada = true }
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if webView === webViewNova {
                descartarNova()
                return
            }
            let bridge = self.bridge
            DispatchQueue.main.async {
                if !bridge.paginaCarregada { bridge.paginaCarregada = true }
            }
        }

        // Quando a página pede microfone/câmera, o app concede —
        // o iOS mostra o pedido de permissão do app na primeira vez.
        func webView(_ webView: WKWebView,
                     requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                     initiatedByFrame frame: WKFrameInfo,
                     type: WKMediaCaptureType,
                     decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(.grant)
        }
    }
}
