# Komma — app nativo (casca)

A casca nativa do **Komma**, o afinador de violino e violão: um app SwiftUI + WKWebView que emoldura o site publicado e o transforma em app de iPhone.

O afinador em si (a página) vive no repositório do site: **[desejonas/komma](https://github.com/desejonas/komma)** — publicado em https://desejonas.github.io/komma/. Como a casca só emoldura o site, **toda atualização do Komma entra sozinha** a cada publicação; só mudanças na moldura pedem um novo Run.

## O que a moldura faz

1. **Microfone em nome do app** — o pedido de permissão é do Komma, e dentro do app a trava de captura da web não existe.
2. **Feedback tátil de verdade** — a página pede vibração nos momentos certos, mas o iPhone ignora esses pedidos na web; um script injetado traduz cada pedido pra háptica real do aparelho, em intensidade cheia.
3. **Barrinha em Liquid Glass** — embaixo da página (sem sobrepor nada), com os modos Diapasão e Metrônomo comandando a página; a faixa acompanha o tema do sistema.
4. **Sessão de áudio estável** — `playAndRecord` com saída pelo alto-falante, configurada fora da thread principal: tocar e captar ao mesmo tempo, sem o iOS reconfigurar o áudio no meio de um tom.
5. **Liberação do microfone ao sair** — quando o app vai pra segundo plano, a casca manda a página soltar a captura por completo (`window.__kommaReleaseForExit`); ao voltar, um toque no diapasão liga de novo.

## Como instalar no seu iPhone (Xcode, gratuito)

1. Baixe este repositório e abra **`Untitled Project.xcodeproj`** no Xcode.
2. Adicione seu ID Apple: Xcode → Settings → Accounts.
3. Selecione o projeto → target **MyApp** → aba **Signing & Capabilities** → **Team**: sua Personal Team.
4. Conecte o iPhone por cabo, selecione-o como destino e aperte **Run** (▶).
5. Na primeira vez: ative o **Modo Desenvolvedor** no iPhone (Ajustes → Privacidade e Segurança) e confie no seu certificado (Ajustes → Geral → VPN e Gerenciamento de Dispositivos).

A instalação com a conta gratuita **expira em 7 dias**; renovar = abrir o projeto e apertar Run de novo (ilimitado). Nada se perde: o app não guarda estado — o Komma nasce do padrão de fábrica a cada abertura, por desenho.

## Nomes

O projeto ainda carrega os nomes do modelo do Xcode (`Untitled Project`, target `MyApp`, bundle `com.desejonas.MyApp`); o nome de exibição é **Komma** e o ícone é o oficial (o **k** azul #1877F2 sobre preto).
