# Pipa Vento

Pipa Vento é um jogo 2D original de combate aéreo. A partida combina controle por arrasto, vento variável, linhas animadas, tensão progressiva e três adversários com movimento orbital. A referência visual foi usada apenas como inspiração de gênero; personagens, interface, arte e lógica foram produzidos para este projeto.

## Como jogar

Escolha Aurora, Raio ou Maré e toque em **Levantar voo**. Arraste a pipa para aproximar sua linha das pipas rivais. Quando uma linha rival fica tensionada por tempo suficiente, ela é cortada. Evite manter contato excessivo: a tensão da sua própria linha também cresce.

O jogo aceita toque, mouse, WASD e setas. Use **P**, **Esc** ou o botão no HUD para pausar. A interface se adapta a retrato e paisagem e usa a área disponível sem depender de uma resolução fixa.

## Estrutura

- `scripts/main.gd`: simulação, IA, desenho procedural, HUD, efeitos e estados da partida.
- `scenes/main.tscn`: cena principal Godot.
- `assets/pipavento/arena-sky.png`: fundo original da arena.
- `assets/share/pipavento-icon.png`: ícone e favicon originais.
- `web/loading.html`: tela de carregamento Web em português brasileiro.

## Executar e validar

```bash
npm run check
npm run preview:build
npm run preview:status
```

Para rodar localmente com Godot:

```bash
godot --path . --editor
# ou
godot --path . --debug
```

## Exportação

O preset Web está em `export_presets.cfg` e aponta para `web/loading.html`. O projeto também pode ser aberto no Godot para exportação nativa. O Sandbox Linux não possui Xcode nem assinatura Apple, então um `.ipa` instalável não é gerado aqui. O workflow opcional em `.github/workflows/ios-unsigned.yml` prepara um artefato de exportação em runner macOS; ele não transforma um pacote não assinado em aplicativo instalável em um iPhone.

## Licença e originalidade

Os assets de Pipa Vento foram criados para este projeto. O jogo não copia código, arte, nomes ou interface do site usado como inspiração.
