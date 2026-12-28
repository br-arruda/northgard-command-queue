# Northgard Command Queue

Mod experimental de movimentação para partidas locais de Northgard no Windows de 64 bits. Use **Shift + clique esquerdo** para marcar até 32 destinos pendentes por combatente.

**Estado da versão 0.2** — A fila não funcionou no primeiro teste da 0.1 dentro do jogo. A 0.2 inclui diagnóstico e aguarda validação no cliente. Os 22 testes simulados passam em Node.js.

## Instalação

1. Crie um mapa de teste no editor do Northgard ou use um mapa de teste existente. O repositório não inclui um mapa.
2. Copie [script.hx](CommandQueueSP/script.hx) para a pasta do mapa em `Northgard/mods/`, ao lado de `map.dat`. Guarde uma cópia de qualquer script anterior.
3. Comece uma nova partida local com esse mapa. Procure a mensagem **CQ 0.2 | Pronto**.
4. Selecione um guerreiro parado. Segure Shift e clique com o botão esquerdo em três pontos do chão livre, formando um triângulo. Confira a numeração dos pontos e observe se ele percorre os três trechos.

O clique direito dá uma ordem normal e limpa a fila da seleção. Esc descarta os pontos pendentes e preserva o deslocamento em curso. A fila não persiste ao recarregar a partida.

## Diagnóstico e testes

Veja os códigos de diagnóstico e o teste de carregamento em [LEIA-ME.txt](LEIA-ME.txt). Se a fila falhar, registre a versão do jogo, a unidade selecionada, o último aviso e o comportamento observado.

Com Node.js 22 ou superior, rode `node test.cjs` na raiz do projeto. O teste traduz um subconjunto do script para JavaScript e simula as unidades e os eventos de entrada. A integração com o interpretador e a interface do Northgard precisa ser testada no jogo.

## Referências

- [Guia de mods da Shiro Games](https://northgard.net/map-editor/how-to-mod/)
- [Attack Move Controls MP, de 강두](https://steamcommunity.com/sharedfiles/filedetails/?id=3815230101), referência para a integração com os controles. O mod funciona de forma independente e utiliza recursos internos que podem mudar com atualizações do jogo.
