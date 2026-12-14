-- TomoModForever 2.0.2: fixes from players' diagnostics reports (world map action
-- blocked in combat, invisible Cooldown Manager icons catching clicks, totem bar),
-- the hunting feats scroll bar and more messages left out of the reports.
-- No "+", guillemets or bullets in the What's New strings: the font may not carry them.

TomoMod_RegisterLocale("enUS", {
    ["wn_202_map"] = "Fixed - World map: no more action blocked error on the quest pins in combat. The map reveal no longer hooks into the way the map creates its pins, and the quest complete toast no longer opens the quest log in combat.",
    ["wn_202_cdm"] = "Fixed - Cooldown Manager: a bar you hid in TMF's options left its icons clickable while invisible. In combat, mostly in dungeons, they blocked clicks in the middle of the screen. Hidden bars now let the clicks through, and their icons work as before once shown again.",
    ["wn_202_totem"] = "Fixed - Totem bar: no more Lua error when the game hides the totems' details (secret values). The bar stays for shamans only.",
    ["wn_202_huntfeats"] = "Hunting feats: the list has a real scroll bar. Drag it, or click the track to jump there.",
    ["wn_202_diag"] = "Diagnostics: messages such as you must be in stealth mode no longer appear in the reports, in every language.",
})

TomoMod_RegisterLocale("frFR", {
    ["wn_202_map"] = "Corrigé - Carte du monde : plus d'erreur d'action bloquée sur les marqueurs de quête en combat. La révélation de la carte ne s'accroche plus à la création des marqueurs, et la notification de quête terminée n'ouvre plus le journal de quêtes en combat.",
    ["wn_202_cdm"] = "Corrigé - Cooldown Manager : une barre masquée dans les options de TMF laissait ses icônes cliquables alors qu'elles étaient invisibles. En combat, surtout en donjon, elles bloquaient les clics au milieu de l'écran. Les barres masquées laissent maintenant passer les clics, et leurs icônes refonctionnent comme avant une fois réaffichées.",
    ["wn_202_totem"] = "Corrigé - Barre de totems : plus d'erreur Lua quand le jeu masque le détail des totems (valeurs secrètes). La barre reste réservée aux chamans.",
    ["wn_202_huntfeats"] = "Hauts faits de chasse : la liste a une vraie barre de défilement. Fais-la glisser, ou clique sur le rail pour y aller directement.",
    ["wn_202_diag"] = "Diagnostic : les messages comme Vous devez être en mode Camouflage n'apparaissent plus dans les rapports, dans toutes les langues.",
})

TomoMod_RegisterLocale("deDE", {
    ["wn_202_map"] = "Behoben - Weltkarte: kein Fehler wegen blockierter Aktion mehr an den Questmarkierungen im Kampf. Die Kartenaufdeckung hängt sich nicht mehr in die Erstellung der Markierungen ein, und die Benachrichtigung Quest abgeschlossen öffnet das Questlog im Kampf nicht mehr.",
    ["wn_202_cdm"] = "Behoben - Cooldown Manager: Eine in den TMF-Optionen ausgeblendete Leiste ließ ihre Symbole unsichtbar, aber anklickbar. Im Kampf, vor allem in Dungeons, blockierten sie Klicks in der Bildschirmmitte. Ausgeblendete Leisten lassen Klicks jetzt durch, und ihre Symbole funktionieren wie zuvor, sobald sie wieder angezeigt werden.",
    ["wn_202_totem"] = "Behoben - Totemleiste: kein Lua-Fehler mehr, wenn das Spiel die Details der Totems verbirgt (geheime Werte). Die Leiste bleibt Schamanen vorbehalten.",
    ["wn_202_huntfeats"] = "Jagderfolge: Die Liste hat eine echte Bildlaufleiste. Zieh sie, oder klick auf die Schiene, um direkt dorthin zu springen.",
    ["wn_202_diag"] = "Diagnose: Meldungen wie Ihr müsst verstohlen sein erscheinen in keiner Sprache mehr in den Berichten.",
})

TomoMod_RegisterLocale("esES", {
    ["wn_202_map"] = "Corregido - Mapa del mundo: ya no hay error de acción bloqueada en los marcadores de misión en combate. La revelación del mapa ya no se engancha a la creación de los marcadores, y la notificación de misión completada ya no abre el registro de misiones en combate.",
    ["wn_202_cdm"] = "Corregido - Cooldown Manager: una barra ocultada en las opciones de TMF dejaba sus iconos invisibles pero clicables. En combate, sobre todo en mazmorras, bloqueaban los clics en el centro de la pantalla. Las barras ocultas dejan pasar ahora los clics, y sus iconos funcionan como antes al volver a mostrarse.",
    ["wn_202_totem"] = "Corregido - Barra de tótems: ya no hay error de Lua cuando el juego oculta los detalles de los tótems (valores secretos). La barra sigue siendo solo para chamanes.",
    ["wn_202_huntfeats"] = "Logros de caza: la lista tiene una barra de desplazamiento de verdad. Arrástrala, o haz clic en el riel para ir directamente.",
    ["wn_202_diag"] = "Diagnóstico: los mensajes como Debes estar en modo sigilo ya no aparecen en los informes, en ningún idioma.",
})

TomoMod_RegisterLocale("itIT", {
    ["wn_202_map"] = "Corretto - Mappa del mondo: niente più errore di azione bloccata sui segnalini delle missioni in combattimento. La rivelazione della mappa non si aggancia più alla creazione dei segnalini, e la notifica di missione completata non apre più il registro delle missioni in combattimento.",
    ["wn_202_cdm"] = "Corretto - Cooldown Manager: una barra nascosta nelle opzioni di TMF lasciava le sue icone invisibili ma cliccabili. In combattimento, soprattutto nelle spedizioni, bloccavano i clic al centro dello schermo. Le barre nascoste ora lasciano passare i clic, e le loro icone funzionano come prima quando vengono mostrate di nuovo.",
    ["wn_202_totem"] = "Corretto - Barra dei totem: niente più errore Lua quando il gioco nasconde i dettagli dei totem (valori segreti). La barra resta riservata agli sciamani.",
    ["wn_202_huntfeats"] = "Imprese di caccia: l'elenco ha una vera barra di scorrimento. Trascinala, o fai clic sulla guida per andare direttamente lì.",
    ["wn_202_diag"] = "Diagnostica: i messaggi come Devi essere in modalità furtiva non compaiono più nei rapporti, in nessuna lingua.",
})

TomoMod_RegisterLocale("ptBR", {
    ["wn_202_map"] = "Corrigido - Mapa-múndi: não há mais erro de ação bloqueada nos marcadores de missão em combate. A revelação do mapa não se prende mais à criação dos marcadores, e a notificação de missão concluída não abre mais o registro de missões em combate.",
    ["wn_202_cdm"] = "Corrigido - Cooldown Manager: uma barra ocultada nas opções do TMF deixava seus ícones invisíveis, mas clicáveis. Em combate, sobretudo em masmorras, eles bloqueavam os cliques no meio da tela. As barras ocultas agora deixam os cliques passarem, e seus ícones funcionam como antes quando voltam a ser exibidos.",
    ["wn_202_totem"] = "Corrigido - Barra de totens: não há mais erro de Lua quando o jogo oculta os detalhes dos totens (valores secretos). A barra continua só para xamãs.",
    ["wn_202_huntfeats"] = "Feitos de caça: a lista tem uma barra de rolagem de verdade. Arraste-a, ou clique no trilho para ir direto até lá.",
    ["wn_202_diag"] = "Diagnóstico: mensagens como Você precisa estar em modo furtivo não aparecem mais nos relatórios, em nenhum idioma.",
})
