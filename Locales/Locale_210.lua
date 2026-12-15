-- TomoModForever 2.1.0: the Grimoire (settings docked on the screen edge, one
-- seal per element), the Campfire (setup: complete, discovery or custom), one
-- HUD (Forever), lighter textures.
-- No "+", guillemets or bullets in the What's New strings: the font may not carry them.

TomoMod_RegisterLocale("enUS", {
    ["wn_210_grimoire"] = "New - The Grimoire replaces the settings window. It opens against the edge of the screen, so your game stays visible. One chapter per family of elements, one card per element, one seal to light it or put it out. Hover a card: the real element glows on screen.",
    ["wn_210_campfire"] = "New - The Campfire replaces the setup wizard. Complete lights every element, Discovery lights the essentials and asks five simple questions, Custom lists every element with its seal. Then the colour of the patterns and the side of the Grimoire. Run it again with /tmf install.",
    ["wn_210_more"] = "Changed - No more simple and expert modes. Each page folds its advanced settings under More settings, remembered page by page. The TMF action bars, the threat bar, DoT finish and the auction house tools are now elements with their own switch.",
    ["wn_210_hud"] = "Changed - One HUD: the Forever look with the game's own art. The TMF and Animation looks are gone; your profile moves to the Forever look by itself. Width and scale of each frame are on its page.",
    ["wn_210_meter"] = "New - The damage meter can be switched off like any element (Combat chapter). Blizzard's own meter comes back when it is.",
    ["wn_210_light"] = "Changed - Lighter download: the textures are compressed and the oversized ones resized, the unused ones removed (from 52 MB to about 24 MB of assets).",
    ["wn_210_sell"] = "New - Selling at the auction house: a TMF selling tab lists what your bags can sell, with a suggested price from the last scan (a few percent under the lowest), the deposit, and a Sell button on each line for a one-click post.",
    ["wn_210_spells"] = "New - Spells tab in the codex (/codex sorts): every spell of your class trainer, level by level, with its price, what you know and what is left to learn now.",
    ["wn_210_reload"] = "New - The reload buttons (chat sidebar, Grimoire, Campfire, reload banner, edit mode, TMF dialogs) now reload through a secure button: no more action blocked by an addon after a long session.",
    ["wn_210_fixes"] = "Fixed - The Castbars page stopped halfway with a build error: the cards of each castbar (player, target, focus, pet, boss) are back. A dungeon map opened from the codex now opens beside it instead of over it.",
})

TomoMod_RegisterLocale("frFR", {
    ["wn_210_grimoire"] = "Nouveau - Le Grimoire remplace la fenêtre des réglages. Il s'ouvre contre le bord de l'écran : ton jeu reste visible. Un chapitre par famille d'éléments, une carte par élément, un sceau pour l'allumer ou l'éteindre. Survole une carte : l'élément réel brille à l'écran.",
    ["wn_210_campfire"] = "Nouveau - Le Feu de camp remplace l'assistant d'installation. Complète allume tout, Découverte allume l'essentiel et pose cinq questions simples, À la carte liste chaque élément avec son sceau. Ensuite la couleur des motifs et le côté du Grimoire. À relancer avec /tmf install.",
    ["wn_210_more"] = "Changé - Fini les modes simple et expert. Chaque page replie ses réglages avancés sous Plus de réglages, mémorisé page par page. Les barres d'action TMF, la barre de menace, l'achèvement par DoT et les outils de l'hôtel des ventes sont maintenant des éléments avec leur propre sceau.",
    ["wn_210_hud"] = "Changé - Un seul HUD : le style Forever avec l'art du jeu. Les styles TMF et Animation disparaissent ; ton profil passe tout seul au style Forever. Largeur et échelle de chaque cadre sont sur sa page.",
    ["wn_210_meter"] = "Nouveau - Le compteur de dégâts s'éteint comme n'importe quel élément (chapitre Combat). Celui de Blizzard revient alors.",
    ["wn_210_light"] = "Changé - Téléchargement plus léger : textures compressées, les trop grandes redimensionnées, les inutilisées retirées (de 52 Mo à environ 24 Mo de fichiers).",
    ["wn_210_sell"] = "Nouveau - Vente à l'hôtel des ventes : l'onglet Ventes TMF liste ce que tes sacs peuvent vendre, avec un prix conseillé tiré du dernier scan (quelques pour cent sous le plus bas), le dépôt, et un bouton Vendre par ligne pour mettre en vente en un clic.",
    ["wn_210_spells"] = "Nouveau - Onglet Sorts dans le codex (/codex sorts) : tous les sorts de ton maître de classe, niveau par niveau, avec leur prix, ce que tu connais et ce qui reste à apprendre maintenant.",
    ["wn_210_reload"] = "Nouveau - Les boutons de rechargement (barre latérale du chat, Grimoire, Feu de camp, bandeau de rechargement, mode édition, fenêtres TMF) passent par un bouton sécurisé : plus d'action bloquée par un addon après une longue session.",
    ["wn_210_fixes"] = "Corrigé - La page Barres d'incantation s'arrêtait à mi-chemin sur une erreur de construction : les cartes de chaque barre (joueur, cible, focalisation, familier, boss) sont de retour. Une carte de donjon ouverte depuis le codex s'ouvre maintenant à côté au lieu de par-dessus.",
})

TomoMod_RegisterLocale("deDE", {
    ["wn_210_grimoire"] = "Neu - Das Grimoire ersetzt das Einstellungsfenster. Es öffnet sich am Bildschirmrand, dein Spiel bleibt sichtbar. Ein Kapitel pro Elementfamilie, eine Karte pro Element, ein Siegel zum Ein- oder Ausschalten. Fahr über eine Karte: das echte Element leuchtet auf dem Bildschirm.",
    ["wn_210_campfire"] = "Neu - Das Lagerfeuer ersetzt den Einrichtungsassistenten. Komplett schaltet alles ein, Entdeckung das Wesentliche mit fünf einfachen Fragen, Individuell listet jedes Element mit seinem Siegel. Danach die Farbe der Muster und die Seite des Grimoires. Erneut mit /tmf install.",
    ["wn_210_more"] = "Geändert - Keine Einfach- und Expertenmodi mehr. Jede Seite faltet ihre erweiterten Einstellungen unter Mehr Einstellungen, pro Seite gemerkt. TMF-Aktionsleisten, Bedrohungsleiste, DoT-Abschluss und Auktionshaus-Werkzeuge sind jetzt Elemente mit eigenem Siegel.",
    ["wn_210_hud"] = "Geändert - Ein HUD: der Forever-Stil mit der Grafik des Spiels. Die Stile TMF und Animation entfallen; dein Profil wechselt von selbst zum Forever-Stil. Breite und Skalierung jedes Rahmens stehen auf seiner Seite.",
    ["wn_210_meter"] = "Neu - Der Schadensmesser lässt sich wie jedes Element ausschalten (Kapitel Kampf). Dann kehrt der von Blizzard zurück.",
    ["wn_210_light"] = "Geändert - Leichterer Download: Texturen komprimiert, zu große verkleinert, ungenutzte entfernt (von 52 MB auf etwa 24 MB Dateien).",
    ["wn_210_sell"] = "Neu - Verkaufen im Auktionshaus: der Reiter TMF-Verkauf listet, was deine Taschen verkaufen können, mit einem Preisvorschlag aus dem letzten Scan (ein paar Prozent unter dem niedrigsten), der Anzahlung und einem Verkaufen-Knopf pro Zeile.",
    ["wn_210_spells"] = "Neu - Reiter Zauber im Kodex (/codex sorts): alle Zauber deines Klassenlehrers, Stufe für Stufe, mit Preis, was du kennst und was jetzt noch zu lernen ist.",
    ["wn_210_reload"] = "Neu - Die Neuladen-Knöpfe (Chat-Seitenleiste, Grimoire, Lagerfeuer, Neuladen-Banner, Bearbeitungsmodus, TMF-Dialoge) laden jetzt über einen sicheren Knopf neu: keine durch ein Addon blockierte Aktion mehr nach einer langen Sitzung.",
    ["wn_210_fixes"] = "Behoben - Die Seite Zauberleisten brach mittendrin mit einem Aufbaufehler ab: die Karten jeder Leiste (Spieler, Ziel, Fokus, Begleiter, Boss) sind zurück. Eine aus dem Kodex geöffnete Dungeonkarte öffnet sich jetzt daneben statt darüber.",
})

TomoMod_RegisterLocale("esES", {
    ["wn_210_grimoire"] = "Nuevo - El Grimorio sustituye a la ventana de ajustes. Se abre contra el borde de la pantalla: tu juego sigue visible. Un capítulo por familia de elementos, una carta por elemento, un sello para encenderlo o apagarlo. Pasa el ratón por una carta: el elemento real brilla en pantalla.",
    ["wn_210_campfire"] = "Nuevo - La Hoguera sustituye al asistente de instalación. Completa enciende todo, Descubrimiento enciende lo esencial y hace cinco preguntas sencillas, A la carta lista cada elemento con su sello. Luego el color de los motivos y el lado del Grimorio. Vuelve con /tmf install.",
    ["wn_210_more"] = "Cambiado - Se acabaron los modos simple y experto. Cada página pliega sus ajustes avanzados bajo Más ajustes, recordado página por página. Las barras de acción TMF, la barra de amenaza, el remate por DoT y las herramientas de subasta son ahora elementos con su propio sello.",
    ["wn_210_hud"] = "Cambiado - Un solo HUD: el estilo Forever con el arte del juego. Los estilos TMF y Animación desaparecen; tu perfil pasa solo al estilo Forever. Ancho y escala de cada marco están en su página.",
    ["wn_210_meter"] = "Nuevo - El medidor de daño se apaga como cualquier elemento (capítulo Combate). El de Blizzard vuelve entonces.",
    ["wn_210_light"] = "Cambiado - Descarga más ligera: texturas comprimidas, las demasiado grandes reducidas, las no usadas quitadas (de 52 MB a unos 24 MB de archivos).",
    ["wn_210_sell"] = "Nuevo - Vender en la casa de subastas: la pestaña Ventas TMF lista lo que tus bolsas pueden vender, con un precio sugerido del último escaneo (unos puntos por debajo del más bajo), el depósito y un botón Vender por línea.",
    ["wn_210_spells"] = "Nuevo - Pestaña Hechizos en el códice (/codex sorts): todos los hechizos de tu instructor de clase, nivel a nivel, con su precio, lo que conoces y lo que queda por aprender ahora.",
    ["wn_210_reload"] = "Nuevo - Los botones de recarga (barra lateral del chat, Grimorio, Hoguera, aviso de recarga, modo edición, diálogos TMF) recargan ahora mediante un botón seguro: se acabó la acción bloqueada por un addon tras una sesión larga.",
    ["wn_210_fixes"] = "Corregido - La página Barras de lanzamiento se detenía a mitad con un error de construcción: vuelven las cartas de cada barra (jugador, objetivo, foco, mascota, jefe). Un mapa de mazmorra abierto desde el códice se abre ahora al lado en vez de encima.",
})

TomoMod_RegisterLocale("itIT", {
    ["wn_210_grimoire"] = "Nuovo - Il Grimorio sostituisce la finestra delle impostazioni. Si apre contro il bordo dello schermo: il gioco resta visibile. Un capitolo per famiglia di elementi, una carta per elemento, un sigillo per accenderlo o spegnerlo. Passa sopra una carta: l'elemento reale brilla sullo schermo.",
    ["wn_210_campfire"] = "Nuovo - Il Fuoco da campo sostituisce l'installazione guidata. Completa accende tutto, Scoperta accende l'essenziale e fa cinque domande semplici, Su misura elenca ogni elemento con il suo sigillo. Poi il colore dei motivi e il lato del Grimorio. Da rilanciare con /tmf install.",
    ["wn_210_more"] = "Cambiato - Niente più modalità semplice ed esperto. Ogni pagina piega le impostazioni avanzate sotto Altre impostazioni, ricordato pagina per pagina. Barre d'azione TMF, barra della minaccia, finitura con DoT e strumenti della casa d'aste sono ora elementi con il proprio sigillo.",
    ["wn_210_hud"] = "Cambiato - Un solo HUD: lo stile Forever con la grafica del gioco. Gli stili TMF e Animazione spariscono; il tuo profilo passa da solo allo stile Forever. Larghezza e scala di ogni riquadro sono nella sua pagina.",
    ["wn_210_meter"] = "Nuovo - Il misuratore di danni si spegne come qualsiasi elemento (capitolo Combattimento). Torna allora quello di Blizzard.",
    ["wn_210_light"] = "Cambiato - Download più leggero: texture compresse, quelle troppo grandi ridotte, quelle inutilizzate rimosse (da 52 MB a circa 24 MB di file).",
    ["wn_210_sell"] = "Nuovo - Vendere alla casa d'aste: la scheda Vendite TMF elenca ciò che le tue borse possono vendere, con un prezzo suggerito dall'ultima scansione (qualche punto sotto il più basso), il deposito e un pulsante Vendi per riga.",
    ["wn_210_spells"] = "Nuovo - Scheda Incantesimi nel codice (/codex sorts): tutti gli incantesimi del tuo istruttore di classe, livello per livello, con prezzo, ciò che conosci e ciò che resta da imparare ora.",
    ["wn_210_reload"] = "Nuovo - I pulsanti di ricarica (barra laterale della chat, Grimorio, Fuoco da campo, avviso di ricarica, modalità modifica, finestre TMF) ricaricano ora tramite un pulsante sicuro: niente più azione bloccata da un addon dopo una lunga sessione.",
    ["wn_210_fixes"] = "Corretto - La pagina Barre di lancio si fermava a metà con un errore di costruzione: tornano le carte di ogni barra (giocatore, bersaglio, focus, famiglio, boss). Una mappa di spedizione aperta dal codice si apre ora accanto invece che sopra.",
})

TomoMod_RegisterLocale("ptBR", {
    ["wn_210_grimoire"] = "Novo - O Grimório substitui a janela de configurações. Ele abre encostado na borda da tela: o jogo continua visível. Um capítulo por família de elementos, uma carta por elemento, um selo para acender ou apagar. Passe o mouse numa carta: o elemento real brilha na tela.",
    ["wn_210_campfire"] = "Novo - A Fogueira substitui o assistente de instalação. Completa acende tudo, Descoberta acende o essencial e faz cinco perguntas simples, Personalizada lista cada elemento com seu selo. Depois a cor dos padrões e o lado do Grimório. Volte com /tmf install.",
    ["wn_210_more"] = "Alterado - Não há mais modos simples e especialista. Cada página dobra suas configurações avançadas em Mais configurações, lembrado página por página. Barras de ação TMF, barra de ameaça, finalização por DoT e ferramentas da casa de leilões agora são elementos com seu próprio selo.",
    ["wn_210_hud"] = "Alterado - Um só HUD: o estilo Forever com a arte do jogo. Os estilos TMF e Animação saem; seu perfil passa sozinho para o estilo Forever. Largura e escala de cada quadro ficam na página dele.",
    ["wn_210_meter"] = "Novo - O medidor de dano pode ser apagado como qualquer elemento (capítulo Combate). O da Blizzard volta então.",
    ["wn_210_light"] = "Alterado - Download mais leve: texturas comprimidas, as grandes demais reduzidas, as não usadas removidas (de 52 MB para cerca de 24 MB de arquivos).",
    ["wn_210_sell"] = "Novo - Vender na casa de leilões: a aba Vendas TMF lista o que suas bolsas podem vender, com um preço sugerido do último scan (alguns por cento abaixo do menor), o depósito e um botão Vender por linha.",
    ["wn_210_spells"] = "Novo - Aba Feitiços no códice (/codex sorts): todos os feitiços do seu instrutor de classe, nível a nível, com o preço, o que você conhece e o que falta aprender agora.",
    ["wn_210_reload"] = "Novo - Os botões de recarregar (barra lateral do chat, Grimório, Fogueira, aviso de recarga, modo de edição, janelas TMF) agora recarregam por um botão seguro: acabou a ação bloqueada por um addon depois de uma sessão longa.",
    ["wn_210_fixes"] = "Corrigido - A página Barras de lançamento parava no meio com um erro de construção: as cartas de cada barra (jogador, alvo, foco, ajudante, chefe) estão de volta. Um mapa de masmorra aberto pelo códice agora abre ao lado em vez de por cima.",
})
