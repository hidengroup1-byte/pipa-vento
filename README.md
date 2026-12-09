# Pipa Vento 3D

Pipa Vento 3D é um combate aéreo de pipas para navegador, construído em Godot 4. A arena usa câmera 3D, água, ilhas, vento visível, seis pipas, linhas múltiplas e estilos de linha Chileana, Indonésia e Cerol.

## Jogar

Abra o preview Web e clique em **Entrar na arena**. Pilote com WASD, setas ou arraste o mouse/toque sobre a arena. Aproxime a pipa das linhas rivais e use **Espaço** ou **Cortar linha**. O corte depende da distância e da leitura da rajada.

## O que existe na arena

- seis pipas 3D coloridas, com movimento orbital dos rivais;
- linhas de sustentação individuais e linha de confronto;
- tensão, chance de corte, combo e pontuação;
- anéis de vento, água animada, ilhas e balizas;
- controle por teclado, mouse e toque;
- pausa com P ou Esc e reinício com R.

## Desenvolvimento

```bash
npm run check
npm run preview:build
npm run preview:status
```

O jogo foi feito para navegador WebGL e usa desenho 3D procedural autoral. O preview hospedado pelo Webdev é o destino de teste.
