# Northgard Command Queue

Mod experimental de Northgard para partidas locais no Windows de 64 bits. Use **Shift + clique esquerdo** no chão para enfileirar uma marcha ou sobre um inimigo para enfileirar um ataque. Até 32 ordens pendentes por combatente.

## Ordens de grupo na versão 0.3

Cada clique guarda os combatentes selecionados. Você pode mudar a seleção e dar ordens a outro grupo. Os integrantes recebem a ordem na mesma atualização do mod e aguardam o último a chegar antes de seguir para o próximo ponto. A velocidade das unidades e a animação dos ataques continuam a cargo do jogo.

Se ao menos um deles for de uma zona externa para uma zona sua, o grupo só retoma a fila quando todos os sobreviventes estiverem em território próprio, com vida cheia. A regra também vale para um único guerreiro. Deslocar-se entre duas zonas próprias não exige cura.

**Exemplo** — Selecione três combatentes fora do território. Com Shift e o botão esquerdo, marque um ponto na sua base e depois um inimigo. O grupo recua. Se dois já estiverem curados, ambos aguardam o terceiro antes de atacar. O mod não cura unidades. Sem cura disponível, use Esc para cancelar as etapas pendentes ou o clique direito para substituir a ordem.

**Validação** — A versão 0.3 passou em 40 simulações locais. A captura de controles, a leitura de vida e as ordens de grupo ainda precisam de confirmação dentro do Northgard.

## Instalação

1. Crie um mapa de teste no editor do Northgard ou use um mapa de teste existente. O repositório não inclui um mapa.
2. Copie [script.hx](CommandQueueSP/script.hx) para a pasta do mapa em `Northgard/mods/`, ao lado de `map.dat`. Guarde uma cópia de qualquer script anterior.
3. Comece uma nova partida local com esse mapa. Procure a mensagem **CQ 0.3 | Pronto**.
4. Selecione um guerreiro parado. Segure Shift e clique com o botão esquerdo em três pontos do chão livre, formando um triângulo. Confira a numeração dos pontos e observe se ele percorre os três trechos.

O clique direito dá uma ordem normal e limpa a fila da seleção. Esc descarta os pontos pendentes e preserva o deslocamento em curso. A fila não persiste ao recarregar a partida.

## Diagnóstico e testes

Veja os códigos de diagnóstico e o teste de carregamento em [LEIA-ME.txt](LEIA-ME.txt). Se a fila falhar, registre a versão do jogo, a unidade selecionada, o último aviso e o comportamento observado.

Com Node.js 22 ou superior, rode `node test.cjs` na raiz do projeto. O teste traduz um subconjunto do script para JavaScript e simula as unidades e os eventos de entrada. A integração com o interpretador e a interface do Northgard precisa ser testada no jogo.

## Histórico

- **v0.3** — Ordens coletivas, espera por cura no retorno e ataque a uma unidade inimiga.
- **v0.2** — Diagnóstico de entrada e acompanhamento de rotas.
- **v0.1** — Protótipo de movimentação individual. O primeiro teste no jogo não executou a fila.

## Referências

- [Vida de unidades](https://northgard.net/doc/api/current/BaseUnit.html) e [propriedade de zonas](https://northgard.net/doc/api/current/Zone.html) na API do Northgard.
- [Guia de mods da Shiro Games](https://northgard.net/map-editor/how-to-mod/)
- [Attack Move Controls MP, de 강두](https://steamcommunity.com/sharedfiles/filedetails/?id=3815230101), referência para a integração com os controles. O mod funciona de forma independente e utiliza recursos internos que podem mudar com atualizações do jogo.
