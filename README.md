# GEO MINER 0.2.0 — beta
Minecraft 1.21.1, CC:Tweaked 1.117.1, Advanced Peripherals 0.7.58b.

## Instalar
Publique os arquivos na raiz de um repositorio publico. Na turtle: `wget run https://raw.githubusercontent.com/USUARIO/GeoMiner/main/install.lua https://raw.githubusercontent.com/USUARIO/GeoMiner/main/geominer.lua`. Execute `geominer`. Atualize somente em HOME, parado. Nao mova a turtle manualmente.

## Estacao
Picareta e Geo Scanner equipados, bau vanilla acima com carvao e abaixo para recursos, corredor reto livre de seis blocos. Opcao 1 registra HOME e orientacao F3. Opcao 3 testa scanner. Opcao 2 faz um ciclo, 5 repete.

## GPS
Construa quatro computadores com Ender Modems em coordenadas conhecidas, nao coplanares (por exemplo offsets 0,0,0; 10,0,0; 0,0,10; 0,10,0). Em cada um execute `gps host X Y Z` com a coordenada absoluta do computador. Mantenha hosts carregados e ativos; configure startup manualmente se desejar. Coloque um Ender Modem sem nome personalizado no inventario da turtle, apenas uma unidade. Opcao 7 registra GPS HOME; o programa troca temporariamente scanner por modem e volta a equipar scanner. Teste antes de minerar. GPS resolve movimento interrompido se a posicao coincide com origem/destino registrados. Giro interrompido requer orientacao F3 manual. Se a troca de equipamento for interrompida, restaure scanner manualmente. Sem GPS, recuperacao ambigua fica bloqueada.

## Chunks
Opcao 8 gera comandos /forceload add e remove da regiao de trabalho mais margem de scan. Execute como OP na dimensao correta. Carregue tambem os hosts GPS. Nao remova chunks compartilhados com outras maquinas. Sem OP, mantenha jogador proximo ou use outro sistema de chunk loading. Nao ha carregamento dinamico autonomo.

## A*
Busca limitada a 3500 expansoes por tentativa, custo 1 para celula sem bloco conhecido e 3 para bloco mineravel. Verifica bloco imediatamente antes de escavar; replaneja ate 5 vezes. Retorno usa trilha inversa sem escavar. Pedra natural de construcoes fora da zona protegida nao e distinguivel.

## Updates
Opcao 9 ou `geominer update`: URL Raw de geominer.lua, valida versao crescente e sintaxe, guarda copia anterior. A URL fica salva para checagem na proxima abertura em HOME. Nao atualiza durante mineracao. Para restaurar em caso de falha, use `copy /geominer.previous /geominer.lua` depois de remover o arquivo defeituoso. Apenas publique codigo confiavel no repositorio; nao ha assinatura criptografica.

## Limites
Nao testado no Minecraft. GPS e scanner exigem validacao real. Chunks nao mantem servidor desligado ativo. Nao ha garantia contra lava, alteracoes externas ou interrupcao durante troca de equipamentos. Estado antigo pendente sem destino nao pode ser recuperado automaticamente.
