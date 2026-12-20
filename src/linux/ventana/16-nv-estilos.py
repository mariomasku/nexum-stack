# ===================================================================================================
# La ventana (desde la 1.54). Sobre App, que lleva los datos (gui-*), las tareas (con su contraseña) y
# los dialogos, y lanza las mismas ordenes de siempre; App2 cambia la organizacion y el aspecto.
#   - Arriba, siempre a la vista: la version activa (sus servicios al pulsarla), Localhost,
#     phpMyAdmin y los avisos en un solo boton
#   - Proyectos: el cargado en grande (su entorno y su BBDD) y la lista compacta de todos
#   - Versiones de PHP (tabla, e Instalar en un dialogo), Bases de datos, Docker, Dominios y hosts y
#     Configuracion
BLUE = "#0a84ff"
NEW_GREEN = "#30d158"
NEW_CSS = """
.nv-tenue { color: alpha(@theme_fg_color, 0.55); }
.nv-mono { font-family: monospace; }
.nv-chico { font-size: 0.86em; }
.nv-seccion { font-size: 0.78em; font-weight: bold; color: alpha(@theme_fg_color, 0.45); }
.nv-titulo { font-size: 1.2em; font-weight: bold; }
.nv-titulo-grande { font-size: 1.65em; font-weight: bold; }
/* «Dev Stack» del título: sin negrita y en azul, mezclado con el color del texto para que se lea
   bien en los dos temas (más claro sobre el gris oscuro, más oscuro sobre el claro) */
.nv-marca { font-weight: normal; color: mix(%(b)s, @theme_fg_color, 0.22); }
.nv-nexum { font-family: "Goldman"; font-weight: normal; letter-spacing: 1px; }
.nv-lateral { background-color: alpha(@theme_fg_color, 0.035); border-right: 1px solid alpha(@theme_fg_color, 0.08); }
.nv-nav { background: transparent; }
.nv-nav row { padding: 13px 14px; border-radius: 10px; margin: 2px 10px; }
.nv-nav row:hover { background-color: alpha(@theme_fg_color, 0.06); }
.nv-nav row:selected { background-color: %(b)s; color: white; }
.nv-nav row:selected label, .nv-nav row:selected image { color: white; }
/* Apariencia, iconos en color: los del tema, cada uno con el suyo (en la fila elegida, en blanco) */
.nv-nav image.nv-tinte-proyectos { color: #E8A23A; }
/* Correo y Terminal, abajo del menú lateral: como sus apartados, también al pasar el ratón (sin el borde azul de los
   demás botones: por eso con .flat y :not(.titlebutton), que pesan más que esa regla). Terminal, marcado mientras se ve */
button.flat.nv-lateral-boton:not(.titlebutton), button.flat.nv-lateral-boton:not(.titlebutton):hover,
button.flat.nv-lateral-boton:not(.titlebutton):checked, button.flat.nv-lateral-boton:not(.titlebutton):checked:hover,
button.flat.nv-lateral-boton:not(.titlebutton):active {
    padding: 13px 14px; border-radius: 10px; margin: 2px 10px; border: none; box-shadow: none; background-image: none;
    background-color: transparent; min-height: 0; }
button.flat.nv-lateral-boton:not(.titlebutton):hover { background-color: alpha(@theme_fg_color, 0.06); }
button.flat.nv-lateral-boton:not(.titlebutton):checked, button.flat.nv-lateral-boton:not(.titlebutton):checked:hover {
    background-color: %(b)s; }
button.nv-lateral-boton:checked label, button.nv-lateral-boton:checked image { color: white; }
.nv-lateral-pie { border-top: 1px solid alpha(@theme_fg_color, 0.08); padding-top: 6px; }
.nv-nav image.nv-tinte-dominios { color: #1C9C6B; }
.nv-nav image.nv-tinte-config { color: #7C6FD8; }
/* Configuración: la columna de sus apartados */
.nv-subnav-lateral { background-color: alpha(@theme_fg_color, 0.018); border-right: 1px solid alpha(@theme_fg_color, 0.08); }
.nv-subnav-caja { background-color: alpha(@theme_fg_color, 0.035); border: 1px solid alpha(@theme_fg_color, 0.08);
                  border-radius: 12px; padding: 6px 0; }
.nv-subnav row { padding: 9px 12px; margin: 1px 6px; border-radius: 8px; }
/* Barra de arriba mas alta, y el recuadro de la version montada, hundido (como una pantallita). Como en el Mac:
   un velo del color de la letra (en el tema claro, casi el fondo; en el oscuro, algo mas claro) y una sombra suave */
headerbar.nv-cabecera { min-height: 60px; padding-top: 8px; padding-bottom: 8px; }
/* El aviso de abajo (toast): grande, con el logotipo de Nexum. La píldora (el fondo y el borde con los colores
   de su icono) la pinta toast_paint: aquí, solo sus márgenes */
/* Lo que lanza una tarea, con otra en marcha: atenuado, pero se puede pulsar (dice cuál sigue) */
.nv-espera { opacity: 0.7; }
.nv-toast { padding: 15px 40px 15px 34px; }
.nv-toast-texto { font-size: 1.15em; font-weight: 600; }
.nv-pastilla { background-color: alpha(@theme_fg_color, 0.05); border: 1px solid alpha(@theme_fg_color, 0.12); border-radius: 12px;
               padding: 3px 4px; box-shadow: inset 0 1px 3px alpha(black, 0.16); }
.nv-pastilla button { border: none; background: transparent; box-shadow: none; }
.nv-pastilla button.nv-servicios { border-radius: 8px; padding: 2px 8px; }
.nv-pastilla button.nv-servicios:hover, .nv-pastilla button.nv-servicios:checked { background-color: alpha(@theme_fg_color, 0.10); }
/* Arrancar o parar la version desde el visor: solo el icono, verde (▶) o rojo (■), sin recuadro */
.nv-pastilla button.nv-encender { border-radius: 8px; padding: 2px 4px; }
.nv-pastilla button.nv-encender.nv-play { color: %(g)s; }
.nv-pastilla button.nv-encender.nv-stop { color: #e5534b; }
.nv-pastilla button.nv-encender:hover { background-color: alpha(@theme_fg_color, 0.10); }
.nv-pastilla button.nv-encender:disabled { opacity: 0.45; }
/* La terminal de abajo: sin recuadro ni margen, sobre el fondo de la página (como en el Mac); a lo ancho, con su texto a 5 px
   del borde */
.nv-terminal { background: none; border: none; border-radius: 0; box-shadow: none; margin: 0; padding: 0; }
.nv-terminal-vte { border-radius: 0; }
.nv-terminal-fondo { background-color: #1D2228; }
/* Los botones del visor: en varias líneas si no caben (nv_button_flow), sin el relleno ni el resaltado de FlowBox */
.nv-botonera flowboxchild { padding: 0; background: none; }
.nv-sep { background-color: alpha(@theme_fg_color, 0.15); min-width: 1px; margin: 6px 2px; }
.nv-verde { color: %(g)s; }
/* La barra de estado, abajo a lo ancho: a dónde apunta web.local */
.nv-estado { background-color: alpha(@theme_fg_color, 0.035); border-top: 1px solid alpha(@theme_fg_color, 0.08);
             padding: 5px 16px; }
.nv-gris { color: alpha(@theme_fg_color, 0.3); }
/* El botón de Avisos, en amarillo (avisa, no es un error): el triángulo y su número */
.nv-aviso-num { background-color: #ffd60a; color: #1d1d1f; border-radius: 9px; padding: 0 6px; font-size: 0.75em; font-weight: bold; }
.nv-aviso-icono { color: #ffd60a; }
/* El botón de Avisos, junto a ☰: sin recuadro, como él (al pasar el ratón, un fondo suave) */
button.nv-avisos, button.nv-avisos:checked, button.nv-avisos:active { border: none; box-shadow: none; background: transparent; }
button.nv-avisos:hover { background-color: alpha(@theme_fg_color, 0.08); }
.nv-claro .nv-aviso-icono { color: #d4a300; }
/* Los avisos, en tema claro: el naranja más oscuro (sobre blanco, el de los bordes apenas se lee) */
.nv-claro .aviso-rojo, .nv-claro label.error, .nv-claro .estado.soporte-no, .nv-claro .pastilla.peligro,
.nv-claro .nv-etiqueta-roja { color: #B35400; }
.nv-permitida { color: #30d158; }
.nv-claro .nv-permitida { color: #1e9e45; }
.nv-correo-num { background-color: %(b)s; color: white; border-radius: 9px; padding: 0 6px; font-size: 0.75em; font-weight: bold; }
.nv-correo-aviso { color: #ff9f0a; }
/* Una cabecera de tabla que ordena al pulsarla: como las demás, sin recuadro */
button.nv-orden, button.nv-orden:hover { border: none; box-shadow: none; background: transparent; padding: 0; min-height: 0; min-width: 0; }
button.nv-orden:hover label { color: @theme_fg_color; }
/* Botones: redondeados, con borde gris y, al pasar el raton, borde azul (todos, tambien los planos
   y los desplegables; no los de cerrar, maximizar y minimizar). El principal, en azul */
button { border-radius: 8px; }
button:not(.titlebutton) { border-color: alpha(@theme_fg_color, 0.22); }
/* (al pasar el raton, un relleno azul solido, mezclado con el fondo: con solo un 8 por ciento de azul
   transparente se perdia el gris del boton y parecia desactivado) */
button:not(.titlebutton):hover, button:not(.titlebutton):checked:hover {
    border-color: %(b)s; background-image: none; background-color: mix(@theme_bg_color, %(b)s, 0.22);
    box-shadow: none; }
button.flat:not(.titlebutton):hover { border: 1px solid %(b)s; }
button.verde, button.suggested-action, .nv-azul { background-image: none; background-color: %(b)s; color: white; border-color: transparent; box-shadow: none; }
button.verde:hover, .nv-azul:hover { background-color: shade(%(b)s, 1.12); border-color: shade(%(b)s, 1.35); }
button.verde label, button.verde image, .nv-azul label, .nv-azul image { color: white; }
button.verde:disabled, .nv-azul:disabled { background-color: alpha(%(b)s, 0.35); }
button.suggested-action:hover { background-color: shade(%(b)s, 1.12); border-color: shade(%(b)s, 1.35); }
button.suggested-action label { color: white; }
button.suggested-action:disabled { background-color: alpha(%(b)s, 0.35); }
button.suggested-action:disabled label { color: alpha(white, 0.6); }
popover { border-radius: 12px; padding: 5px; }
popover modelbutton { border-radius: 7px; padding: 6px 12px; min-height: 26px; }
popover modelbutton:hover { background-color: %(b)s; color: white; }
/* Con el fondo azul al pasar el raton, la letra y los iconos en blanco (en el tema claro, la letra
   oscura del tema no se veia sobre el azul) */
popover modelbutton:hover label, popover modelbutton:hover image, popover modelbutton:hover arrow { color: white; }
/* El boton del menu: sin recuadro (tampoco al pasar el raton: solo un fondo suave) */
button.flat.nv-hamburguesa:not(.titlebutton), button.flat.nv-hamburguesa:not(.titlebutton):hover,
button.flat.nv-hamburguesa:not(.titlebutton):checked {
    border: 1px solid transparent; box-shadow: none; background-image: none; padding: 6px 8px; }
button.flat.nv-hamburguesa:not(.titlebutton):hover, button.flat.nv-hamburguesa:not(.titlebutton):checked {
    background-color: alpha(@theme_fg_color, 0.08); }
/* Opciones del menu: a todo el ancho, sin borde, y en azul al pasar el raton */
button.flat.nv-menuitem:not(.titlebutton), button.flat.nv-menuitem:not(.titlebutton):hover {
    border: 1px solid transparent; border-radius: 7px; padding: 7px 12px; min-height: 0; }
button.flat.nv-menuitem:not(.titlebutton):hover { background-color: %(b)s; }
button.flat.nv-menuitem:hover label, button.flat.nv-menuitem:hover image { color: white; }
combobox button, entry { border-radius: 8px; }
list.caja, .nv-grupo { background-color: alpha(@theme_fg_color, 0.045); border-radius: 12px; border: 1px solid alpha(@theme_fg_color, 0.07); }
.nv-grupo row { border-bottom: 1px solid alpha(@theme_fg_color, 0.06); }
.nv-grupo row:last-child { border-bottom: none; }
.nv-fila { padding: 8px 14px; }
.nv-cab label { font-size: 0.76em; font-weight: bold; color: alpha(@theme_fg_color, 0.45); }
.nv-zona { background-color: alpha(@theme_fg_color, 0.06); border: 2px dashed alpha(@theme_fg_color, 0.28); border-radius: 12px; }
.nv-zona-lista { background-color: alpha(%(b)s, 0.10); border: 2px solid %(b)s; }
.nv-zona:drop(active) { background-color: alpha(%(b)s, 0.30); border: 2px solid %(b)s; box-shadow: none; }
.nv-bbdd { color: mix(%(b)s, @theme_fg_color, 0.22); font-weight: bold; }
.nv-zona-icono { color: %(b)s; }
.nv-tarjeta { background-color: alpha(@theme_fg_color, 0.045); border: 1px solid alpha(@theme_fg_color, 0.08); border-radius: 14px; padding: 20px 22px; }
/* (Configuración: cada ajuste en su tarjeta, de dos en dos) */
.nv-mosaico { background-color: alpha(@theme_fg_color, 0.045); border: 1px solid alpha(@theme_fg_color, 0.08); border-radius: 12px; padding: 14px 16px; }
.nv-mosaico-titulo { font-weight: 600; }
.nv-etiqueta { font-size: 0.78em; padding: 1px 8px; border-radius: 10px; background-color: alpha(@theme_fg_color, 0.07); color: alpha(@theme_fg_color, 0.75); }
.nv-etiqueta-azul { background-color: alpha(%(b)s, 0.16); color: %(b)s; }
.nv-etiqueta-roja { background-color: alpha(#F38020, 0.16); color: #F38020; }
.nv-chip { font-size: 0.8em; padding: 3px 10px; border-radius: 7px; background-color: alpha(@theme_fg_color, 0.06); }
.nv-chip-docker { background-color: alpha(#1d63ed, 0.16); color: #4c8dff; }
/* (1.60.19) Cada versión de PHP montada, con uno de los colores del logotipo de Nexum: el fondo, el color muy suave;
   la letra, el color en un tono que se lea sobre él (más claro con el tema oscuro, más oscuro con el claro) */
.nv-chip.nv-php-0 { background-color: alpha(#006CB7, 0.22); color: #5AAEF0; }
.nv-chip.nv-php-1 { background-color: alpha(#88BB1D, 0.20); color: #A8D84A; }
.nv-chip.nv-php-2 { background-color: alpha(#FFB608, 0.18); color: #FFC94A; }
.nv-chip.nv-php-3 { background-color: alpha(#FF3B3B, 0.18); color: #FF7A7A; }
.nv-chip.nv-php-4 { background-color: alpha(#F20093, 0.18); color: #FF5CBE; }
.nv-claro .nv-chip.nv-php-0 { background-color: alpha(#006CB7, 0.13); color: #005A99; }
.nv-claro .nv-chip.nv-php-1 { background-color: alpha(#88BB1D, 0.18); color: #4F7300; }
.nv-claro .nv-chip.nv-php-2 { background-color: alpha(#FFB608, 0.22); color: #8F6200; }
.nv-claro .nv-chip.nv-php-3 { background-color: alpha(#FF3B3B, 0.13); color: #C21818; }
.nv-claro .nv-chip.nv-php-4 { background-color: alpha(#F20093, 0.12); color: #B0006B; }
.nv-selectores { background-color: alpha(@theme_fg_color, 0.05); border: 1px solid alpha(@theme_fg_color, 0.12); border-radius: 12px;
                 padding: 12px 14px; box-shadow: inset 0 1px 3px alpha(black, 0.16); }
/* El boton de vincular (cambiar la BBDD de cada version): azul al pasar el raton */
.nv-selectores button:hover { background-image: none; background-color: %(b)s; border-color: %(b)s; }
.nv-selectores button:hover image, .nv-selectores button:hover label, .nv-selectores button:hover cellview,
.nv-selectores button:hover arrow { color: white; }
.nv-pie { border-top: 1px solid alpha(@theme_fg_color, 0.08); }
.nv-cargada { background-color: alpha(%(b)s, 0.10); }
.nv-elegida { background-color: alpha(@theme_fg_color, 0.06); }
.nv-discontinuo { border-style: dashed; }
.nv-proyecto-btn, .nv-proyecto-btn button { background-image: none; background-color: transparent; box-shadow: none;
                                           border: 1px solid alpha(@theme_fg_color, 0.22); }
.nv-proyecto-btn:hover, .nv-proyecto-btn button:hover { border-color: %(b)s; background-color: alpha(%(b)s, 0.08); }
.nv-proyecto-btn.nv-discontinuo { border-style: dashed; }
/* (un túnel abierto: la web se ve desde fuera) */
.nv-proyecto-btn.nv-boton-cuadrado { padding: 4px; border-radius: 12px; }
/* Visor arriba (Apariencia): botones pequeños y cuadrados en la barra de arriba, con el nombre debajo */
/* (sin el margen de arriba y abajo que el tema pone a los botones de la barra de título: se comía el cuadrado) */
.nv-visor-arriba button { margin: 0; }
.nv-visor-arriba button.nv-visor-btn { padding: 0; border-radius: 10px; min-height: 0; min-width: 0; }
.nv-visor-nombre { font-size: 0.7em; }
/* Los buscadores de Proyectos y Bases de datos: algo más claros y con el borde marcado, para que se vea dónde se escribe */
entry.nv-buscador { background-image: none; background-color: mix(@theme_base_color, @theme_fg_color, 0.10);
                    border: 1px solid alpha(@theme_fg_color, 0.30); min-height: 34px; }
entry.nv-buscador:focus { border-color: %(b)s; }
/* ⋮ del visor de arriba: sin recuadro (tres puntos blancos rellenos, MoreDots); un fondo suave al pasar el ratón */
.nv-visor-arriba button.nv-mas-arriba, .nv-visor-arriba button.nv-mas-arriba:hover, .nv-visor-arriba button.nv-mas-arriba:checked,
.nv-visor-arriba button.nv-mas-arriba:active, .nv-visor-arriba button.nv-mas-arriba:focus {
    border: 1px solid transparent; box-shadow: none; background-image: none; background-color: transparent;
    padding: 0 6px; min-width: 0; min-height: 0; border-radius: 10px; }
.nv-visor-arriba button.nv-mas-arriba:hover, .nv-visor-arriba button.nv-mas-arriba:checked {
    background-color: alpha(@theme_fg_color, 0.08); }
/* Personalizar los botones: dónde cae el que se arrastra (delante o detrás de este) */
.nv-soltar-antes { box-shadow: inset 4px 0 0 @theme_selected_bg_color; }
.nv-soltar-despues { box-shadow: inset -4px 0 0 @theme_selected_bg_color; }
.nv-visor-cargado { font-weight: bold; }
/* El proyecto cargado: sin recuadro, tampoco al pasar el ratón (un borde que aparece movía los demás botones) */
.nv-visor-arriba button.nv-visor-proyecto, .nv-visor-arriba button.nv-visor-proyecto:hover,
.nv-visor-arriba button.nv-visor-proyecto:active, .nv-visor-arriba button.nv-visor-proyecto:focus {
    padding: 2px 8px; border-radius: 10px; border: 1px solid transparent; box-shadow: none; outline: none;
    background-image: none; background-color: transparent; }
.nv-visor-arriba button.nv-visor-proyecto:hover { background-color: alpha(@theme_fg_color, 0.08); }
/* Las versiones de PHP del proyecto, en tarjetas (visor arriba) */
button.nv-version-tarjeta { padding: 12px 14px; border-radius: 12px; background-image: none; box-shadow: none;
                            background-color: alpha(@theme_fg_color, 0.03); border: 1px solid alpha(@theme_fg_color, 0.14); }
button.nv-version-tarjeta:hover { border-color: %(b)s; background-color: alpha(%(b)s, 0.08); }
button.nv-version-tarjeta.nv-version-actual, button.nv-version-tarjeta.nv-version-actual:disabled {
    border-color: alpha(%(g)s, 0.7); background-color: alpha(%(g)s, 0.08); }
button.nv-version-tarjeta:disabled label { color: @theme_fg_color; }
button.nv-version-tarjeta:disabled label.nv-verde { color: %(g)s; }
.nv-version-titulo { font-weight: bold; }
/* Lo de la versión en la barra de estado (visor arriba): como en el recuadro de arriba, sin el recuadro */
.nv-estado-version button { border: none; background: transparent; box-shadow: none; min-height: 0; }
.nv-estado-version button.nv-servicios { border-radius: 8px; padding: 0 8px; }
.nv-estado-version button.nv-servicios:hover, .nv-estado-version button.nv-servicios:checked { background-color: alpha(@theme_fg_color, 0.10); }
.nv-estado-version button.nv-encender { border-radius: 8px; padding: 0 4px; }
.nv-estado-version button.nv-encender.nv-play { color: %(g)s; }
.nv-estado-version button.nv-encender.nv-stop { color: #e5534b; }
.nv-estado-version button.nv-encender:hover { background-color: alpha(@theme_fg_color, 0.10); }
.nv-estado-version button.nv-encender:disabled { opacity: 0.45; }
.nv-estado-version .nv-sep { margin: 2px 2px; }
/* Iconos en color (Apariencia) de los botones: por su función y, los demás, con los colores del logotipo de Nexum */
.nv-tinta-verde { color: #2EA043; }
.nv-tinta-rojo { color: #E5534B; }
.nv-tinta-azul { color: #2F81F7; }
.nv-tinta-naranja { color: #F0883E; }
.nv-tinta-amarillo { color: #D4A300; }
.nv-tinta-morado { color: #A371F7; }
.nv-tinta-turquesa { color: #1F9E95; }
/* (el azul de Nexum, algo más claro con el tema oscuro para que se vea) */
.nv-tinta-nexum-0 { color: #3D9BE0; }
.nv-claro .nv-tinta-nexum-0 { color: #006CB7; }
.nv-tinta-nexum-1 { color: #88BB1D; }
.nv-tinta-nexum-2 { color: #FFB608; }
.nv-tinta-nexum-3 { color: #FF3B3B; }
.nv-tinta-nexum-4 { color: #F20093; }
/* La versión de PHP, pulsable (abre las versiones para cambiar), plana como lo demás de la barra */
button.nv-version-btn { border: none; box-shadow: none; background: transparent; padding: 0 6px; border-radius: 8px; min-height: 0; }
button.nv-version-btn:hover { background-color: alpha(@theme_fg_color, 0.10); }
/* Las versiones, en abanico: cada fila aparece y se coloca un instante después que la anterior, desde la barra. Solo
   cambia lo que sobra arriba y abajo de cada una (su alto no cambia: el desplegable no se mueve) */
@keyframes nv-abanico-arriba { from { opacity: 0; margin-top: 10px; margin-bottom: 0; } to { opacity: 1; margin-top: 5px; margin-bottom: 5px; } }
@keyframes nv-abanico-abajo { from { opacity: 0; margin-top: 0; margin-bottom: 10px; } to { opacity: 1; margin-top: 5px; margin-bottom: 5px; } }
.nv-abanico-arriba { margin-top: 5px; margin-bottom: 5px; animation: nv-abanico-arriba 150ms ease-out both; }
.nv-abanico-abajo { margin-top: 5px; margin-bottom: 5px; animation: nv-abanico-abajo 150ms ease-out both; }
.nv-abanico-0 { animation-delay: 0ms; }
.nv-abanico-1 { animation-delay: 28ms; }
.nv-abanico-2 { animation-delay: 56ms; }
.nv-abanico-3 { animation-delay: 84ms; }
.nv-abanico-4 { animation-delay: 112ms; }
.nv-abanico-5 { animation-delay: 140ms; }
.nv-abanico-6 { animation-delay: 168ms; }
.nv-abanico-7 { animation-delay: 196ms; }
.nv-abanico-8 { animation-delay: 224ms; }
.nv-abanico-9 { animation-delay: 252ms; }
.nv-abanico-10 { animation-delay: 280ms; }
.nv-abanico-11 { animation-delay: 308ms; }
.nv-proyecto-btn.nv-compartiendo { border-color: #F38020; background-color: alpha(#F38020, 0.10); }
switch:checked { background-color: %(g)s; border-color: transparent; }
.nv-running { font-size: 0.86em; color: %(g)s; }
.nv-exited { font-size: 0.8em; padding: 1px 9px; border-radius: 10px; background-color: alpha(@theme_fg_color, 0.08); color: alpha(@theme_fg_color, 0.6); }
.nv-enlace { color: #4c8dff; }
.nv-dk-icono { border-radius: 8px; background-color: alpha(#1d63ed, 0.14); padding: 5px; }
/* Visor de un proyecto en Docker (al desplegar su fila): como el del proyecto cargado, más pequeño */
.nv-dk-visor { padding: 14px 18px; margin: 4px 12px 10px 38px; }
.nv-stat { background-color: alpha(@theme_fg_color, 0.045); border: 1px solid alpha(@theme_fg_color, 0.07); border-radius: 12px; padding: 14px 16px; }
.nv-cifra { font-size: 1.5em; font-weight: bold; }
/* Botones de siempre (los de la pestaña Docker): borde gris claro y azul al pasar el raton */
button.nv-clasico { background-image: none; background-color: transparent; box-shadow: none;
                    border: 1px solid alpha(@theme_fg_color, 0.16); }
button.nv-clasico:hover { border-color: %(b)s; background-color: alpha(%(b)s, 0.08); }
button.nv-stop image { color: #ff453a; }
button.nv-play image { color: %(g)s; }
/* El boton de la version activa: como «Activar», con borde y letra azules */
button.nv-activa, button.nv-activa:disabled { background-image: none; background-color: transparent; box-shadow: none;
                                             border: 1px solid %(b)s; }
button.nv-activa label, button.nv-activa:disabled label { color: %(b)s; }
/* Punto que parpadea: lo que esta en marcha */
@keyframes nv-latido { 0%% { opacity: 1; } 50%% { opacity: 0.25; } 100%% { opacity: 1; } }
.nv-latido { animation: nv-latido 1.6s ease-in-out infinite; }
/* Tarea en segundo plano, al lado del visor: verde, con la flecha que baja y late */
button.nv-tarea-fondo { background-image: none; box-shadow: none; border-radius: 999px; padding: 2px 10px;
                        border: 1px solid alpha(%(g)s, 0.55); background-color: alpha(%(g)s, 0.12); }
button.nv-tarea-fondo:hover { background-color: alpha(%(g)s, 0.22); }
button.nv-tarea-fondo label, button.nv-tarea-fondo image { color: %(g)s; }
@keyframes nv-baja { 0%% { opacity: 1; -gtk-icon-transform: translateY(-2px); }
                     50%% { opacity: 0.35; -gtk-icon-transform: translateY(2px); }
                     100%% { opacity: 1; -gtk-icon-transform: translateY(-2px); } }
.nv-tarea-flecha { animation: nv-baja 1.1s ease-in-out infinite; }
/* Con la ventana sin foco (o escondida), quietos: no se dibujan sin parar (nv_focus_quiet) */
window.nv-quieta .nv-latido, window.nv-quieta .nv-tarea-flecha { animation: none; }
/* Opciones de los desplegables: fondo azul y letra blanca al pasar el raton */
menu menuitem:hover, .menu menuitem:hover { background-color: %(b)s; }
menu menuitem:hover label, menu menuitem:hover cellview, .menu menuitem:hover label { color: white; }
.nv-barra trough { min-height: 6px; border-radius: 3px; background-color: alpha(@theme_fg_color, 0.08); }
.nv-barra progress { min-height: 6px; border-radius: 3px; background-color: #1d63ed; }
.nv-segmentado { background-color: alpha(@theme_fg_color, 0.07); border-radius: 9px; padding: 2px; }
.nv-segmentado radiobutton, .nv-segmentado button { border-radius: 7px; border: none; background: transparent; box-shadow: none; padding: 3px 14px; }
.nv-segmentado radiobutton:checked, .nv-segmentado button:checked { background-color: alpha(@theme_fg_color, 0.16); }
.nv-dk-proyecto { font-weight: bold; }
.nv-on { color: %(g)s; background-image: none; background-color: alpha(%(g)s, 0.14); border-color: transparent; }
.nv-off { color: #ff453a; background-image: none; background-color: alpha(#ff453a, 0.14); border-color: transparent; }
.nv-on label, .nv-on image { color: %(g)s; }
/* Tema claro: «Encendidos» en azul (el verde no se ve sobre el gris claro) */
.nv-claro .nv-on { color: %(b)s; background-color: alpha(%(b)s, 0.12); }
.nv-claro .nv-on label, .nv-claro .nv-on image { color: %(b)s; }
.nv-off label, .nv-off image { color: #ff453a; }
/* Dialogos: como las pestañas (mismo fondo, botones redondeados con borde) y en azul, no en verde */
dialog, messagedialog { background-color: @theme_bg_color; }
dialog headerbar { min-height: 52px; border-bottom: 1px solid alpha(@theme_fg_color, 0.08); box-shadow: none; }
messagedialog .titlebar { min-height: 10px; }
messagedialog .dialog-action-box { margin: 0; padding: 4px 22px 20px 22px; border-top: none; }
messagedialog .dialog-action-area button, messagedialog .dialog-action-area button:first-child,
messagedialog .dialog-action-area button:last-child {
    border-radius: 8px; min-height: 34px; padding: 4px 18px; margin: 0 5px;
    border: 1px solid alpha(@theme_fg_color, 0.22); }
messagedialog .dialog-action-area button.verde { border-color: transparent; }
messagedialog .dialog-action-area button.destructive-action { border-color: transparent; }
messagedialog image { color: %(b)s; }
messagedialog label.title { font-size: 1.15em; }
dialog .dialog-action-area button { border-radius: 8px; min-height: 32px; padding: 4px 18px; }
progressbar progress { background-image: none; background-color: %(b)s; border-color: %(b)s; }
.opcion.elegida { border-color: %(b)s; background-color: alpha(%(b)s, 0.08); }
list.caja > row:selected, list.caja > row:selected:hover { background-color: alpha(%(b)s, 0.22); }
.pastilla.activa { background-color: %(b)s; }
.icono-seccion.verde-suave, .icono-servicio.verde-suave { background-color: alpha(%(b)s, 0.16); color: %(b)s; }
.texto-activa { color: %(b)s; }
radio:checked, check:checked { background-image: none; background-color: %(b)s; border-color: %(b)s; color: white; }
button.pildora { border-radius: 8px; padding: 6px 20px; }
/* Tareas: barra gruesa con su porcentaje y lo que queda, y el registro como una terminal */
.nv-progreso trough { min-height: 12px; border-radius: 6px; background-color: alpha(@theme_fg_color, 0.10); border: none; }
.nv-progreso progress { min-height: 12px; border-radius: 6px; background-color: %(b)s; border: none; }
.nv-progreso-error progress { background-color: #ff453a; }
.nv-porcentaje { font-weight: bold; }
.nv-hecho { color: %(b)s; }
.nv-consola-marco { border-radius: 10px; background-color: #1d2228; border: 1px solid alpha(black, 0.25); }
textview.nv-consola, textview.nv-consola text { background-color: #1d2228; color: #d7dee6; font-size: 9.5pt; }
expander title > arrow { min-width: 14px; }
/* Apariencia, cristal (.nv-cristal en la ventana): encima del fondo de color difuminado (glass_css),
   las columnas y los paneles translúcidos, con un borde claro y un brillo arriba, como un cristal. Mientras no
   cambia nada no gasta; al redibujar, poco más que sin él (la sombra de los paneles, corta) */
/* (la cabecera, la del visor, sólida: azul oscuro con el tema oscuro y blanca con el claro) */
.nv-cristal headerbar.nv-cabecera, .nv-cristal headerbar.nv-cabecera:backdrop { background-image: none;
    background-color: #14213d; border-bottom: 1px solid alpha(white, 0.08); box-shadow: none; }
.nv-cristal.nv-claro headerbar.nv-cabecera, .nv-cristal.nv-claro headerbar.nv-cabecera:backdrop {
    background-color: #ffffff; border-bottom: 1px solid alpha(black, 0.10); }
.nv-cristal .nv-lateral { background-color: alpha(@theme_bg_color, 0.42); border-right: 1px solid alpha(white, 0.10); }
.nv-cristal .nv-subnav-lateral { background-color: alpha(@theme_bg_color, 0.30); border-right: 1px solid alpha(white, 0.08); }
.nv-cristal list.caja, .nv-cristal .nv-grupo, .nv-cristal .nv-tarjeta, .nv-cristal .nv-mosaico, .nv-cristal .nv-stat,
.nv-cristal .nv-subnav-caja, .nv-cristal .nv-pastilla, .nv-cristal .nv-selectores {
    background-color: alpha(@theme_base_color, 0.42); border: 1px solid alpha(white, 0.13);
    box-shadow: inset 0 1px alpha(white, 0.10), 0 2px 8px alpha(black, 0.14); }
.nv-cristal.nv-claro list.caja, .nv-cristal.nv-claro .nv-grupo, .nv-cristal.nv-claro .nv-tarjeta,
.nv-cristal.nv-claro .nv-mosaico, .nv-cristal.nv-claro .nv-stat, .nv-cristal.nv-claro .nv-subnav-caja {
    background-color: alpha(white, 0.55); border: 1px solid alpha(white, 0.75);
    box-shadow: inset 0 1px alpha(white, 0.9), 0 2px 8px alpha(black, 0.08); }
""" % {"b": BLUE, "g": NEW_GREEN}

KIND_TEXT = {"wp": "WordPress", "ps": "PrestaShop"}

# Tema claro u oscuro de la ventana nueva (solo para ella: el escritorio no se toca)
THEME_FILE = os.path.join(LOG_DIR, "ventana-tema")
# Icono junto al reloj: «no» si se ha apagado en Configuración (sin el fichero, encendido)
TRAY_FILE = os.path.join(LOG_DIR, "ventana-bandeja")


def tray_lib():
    """El módulo del icono junto al reloj (AppIndicator de Ayatana, el de Ubuntu), o None si no está."""
    for name in ("AyatanaAppIndicator3", "AppIndicator3"):
        try:
            gi.require_version(name, "0.1")
            return getattr(__import__("gi.repository", fromlist=[name]), name)
        except (ValueError, ImportError, AttributeError):
            continue
    return None


# Abrir al iniciar sesión: el acceso de inicio de la sesión (el de «Aplicaciones al inicio» de Ubuntu), que
# abre la ventana con --al-iniciar. Solo se toca si es nuestro (lleva AUTOSTART_MARK) y un fichero normal
AUTOSTART_FILE = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config"),
                              "autostart", "nexum.desktop")
AUTOSTART_MARK = "X-Nexum-Inicio=true"
# Abierta al iniciar sesión: con el icono junto al reloj, se queda en él sin enseñar la ventana
START_HIDDEN = os.environ.get("LVM_AL_INICIAR") == "1"


def autostart_read():
    """El acceso de inicio, si es un fichero normal (sin seguir enlaces); None si no está o no se puede leer."""
    try:
        fd = os.open(AUTOSTART_FILE, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except OSError:
        return None
    with os.fdopen(fd, "rb") as f:
        if not stat.S_ISREG(os.fstat(f.fileno()).st_mode):
            return None
        return f.read(65536).decode("utf-8", "replace")


def autostart_on():
    """¿Se abre al iniciar sesión? Solo con nuestro acceso, y sin apagar a mano (Hidden o
    X-GNOME-Autostart-enabled=false, que es lo que hace «Aplicaciones al inicio» al desmarcarlo)."""
    text = autostart_read()
    if text is None or AUTOSTART_MARK not in text.splitlines():
        return False
    lines = [ln.strip().lower() for ln in text.splitlines()]
    return "hidden=true" not in lines and "x-gnome-autostart-enabled=false" not in lines


def autostart_text(script):
    """El acceso de inicio: abre la ventana de este script (con comillas si su ruta lleva espacios)."""
    exe = script if re.fullmatch(r"[A-Za-z0-9/._+-]+", script) else '"%s"' % re.sub(r'(["`$\\])', r"\\\1", script)
    return "\n".join(["[Desktop Entry]", "Type=Application", "Name=Nexum Dev Stack",
                      "Comment=Abre Nexum Dev Stack al iniciar sesión (en Ajustes, General)",
                      "Exec=%s ventana --al-iniciar" % exe, "Icon=nexum", "Terminal=false",
                      "X-GNOME-Autostart-enabled=true", "X-GNOME-Autostart-Delay=5", AUTOSTART_MARK, ""])


def autostart_set(on, script):
    """Enciende (escribe nuestro acceso, 644) o apaga (borra el nuestro; uno que no sea nuestro no se toca).
    Devuelve un texto de error o None."""
    text = autostart_read()
    if os.path.lexists(AUTOSTART_FILE) and (text is None or AUTOSTART_MARK not in text.splitlines()):
        return "%s no es de Nexum Dev Stack (o es un enlace): no se toca. Quítalo o cámbialo a mano." % AUTOSTART_FILE
    try:
        if not on:
            if text is not None:
                os.unlink(AUTOSTART_FILE)
            return None
        os.makedirs(os.path.dirname(AUTOSTART_FILE), mode=0o700, exist_ok=True)
        tmp = AUTOSTART_FILE + ".nuevo"
        if os.path.lexists(tmp):
            os.unlink(tmp)
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o644)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(autostart_text(script))
        os.replace(tmp, AUTOSTART_FILE)
    except OSError as exc:
        return str(exc)
    return None


def tray_wanted():
    try:
        with open(TRAY_FILE, encoding="utf-8") as f:
            return f.read().strip() != "no"
    except OSError:
        return True


def theme_exists(name):
    """¿Hay un tema GTK 3 con ese nombre (del sistema o tuyo)?"""
    if not re.fullmatch(r"[A-Za-z0-9._+-]{1,64}", name or ""):
        return False
    if name in ("Adwaita", "HighContrast"):
        return True
    return any(os.path.isdir(os.path.join(d, name, "gtk-3.0")) for d in
               ("/usr/share/themes", os.path.expanduser("~/.themes"), os.path.expanduser("~/.local/share/themes")))


PAGE_MAX = 1500


def new_page(width=860):
    """Pagina de la ventana nueva: con un ancho minimo y, con la ventana grande (maximizada), crece
    con ella hasta PAGE_MAX; a partir de ahi, centrada."""
    sw = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER)
    content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18, margin=26,
                      halign=Gtk.Align.FILL)
    content.set_size_request(width, -1)
    sw.add(content)

    def fit(_w, alloc):
        side = page_side(alloc.width, [content])
        if content.get_margin_start() != side:
            content.set_margin_start(side)
            content.set_margin_end(side)
    sw.connect("size-allocate", fit)
    return sw, content


def page_side(width, boxes):
    """Margen a cada lado de una página de ancho width: lo que sobra hasta PAGE_MAX, contando con lo que pide su
    contenido (sin los márgenes de ahora). Si no se contara, un contenido más ancho que PAGE_MAX hacía crecer la
    ventana, con ella el margen y con el margen otra vez la ventana, sin parar."""
    need = PAGE_MAX
    for box in boxes:
        least = box.get_preferred_width()[0] - box.get_margin_start() - box.get_margin_end()
        need = max(need, least)
    return max(26, (width - need) // 2)


def nv_button_flow():
    """Caja de los botones del visor: en una línea si caben y, si no, en varias. Así nunca pide más ancho que el
    de su botón más ancho (con los botones grandes, una fila pedía más que la pantalla)."""
    f = css(Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE, homogeneous=False, column_spacing=8, row_spacing=8,
                        min_children_per_line=1, max_children_per_line=40, valign=Gtk.Align.CENTER, hexpand=True),
            "nv-botonera")
    return f


def nv_flow_add(flow, w):
    flow.add(w)
    child = w.get_parent()
    if child is not None:
        child.set_can_focus(False)


def new_split_page(width=860):
    """Como new_page, en dos partes: arriba, fija (no se va al desplazar: el visor de Proyectos), y debajo lo
    que se desplaza (la lista). Devuelve (página, caja de arriba, caja de abajo, su ScrolledWindow)."""
    page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
    top = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18, margin_top=26, margin_bottom=14)
    top.set_size_request(width, -1)
    sw = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, vexpand=True)
    bottom = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=18, margin_bottom=26)
    bottom.set_size_request(width, -1)
    sw.add(bottom)
    page.pack_start(top, False, False, 0)
    page.pack_start(sw, True, True, 0)

    def fit(_w, alloc):
        side = page_side(alloc.width, [top, bottom])
        for box in (top, bottom):
            if box.get_margin_start() != side:
                box.set_margin_start(side)
                box.set_margin_end(side)
    page.connect("size-allocate", fit)
    return page, top, bottom, sw


def nv_dot(on):
    return label("●", "nv-verde" if on else "nv-gris")


def nv_button(icon_name, text=None, tip=None, cb=None, *classes, flat=False):
    b = Gtk.Button(tooltip_text=tip, valign=Gtk.Align.CENTER)
    if flat:
        b.set_relief(Gtk.ReliefStyle.NONE)
    box = Gtk.Box(spacing=6)
    if icon_name is not None:
        box.pack_start(icon_name if isinstance(icon_name, Gtk.Widget) else tint_icon(icon(icon_name), icon_name),
                       False, False, 0)
    if text:
        box.pack_start(Gtk.Label(label=text), False, False, 0)
    b.add(box)
    css(b, *classes)
    if cb:
        b.connect("clicked", cb)
    return b


def kind_icon(kind, size=18):
    return logo({"wp": "wordpress", "ps": "prestashop"}[kind], size) if kind in ("wp", "ps") \
        else icon("folder-symbolic", size)


# Con qué está hecho un proyecto (el campo tech de gui-proyectos, que lo saca el script de sus ficheros), para decirlo
TECH_NAMES = {"wordpress": "WordPress", "prestashop": "PrestaShop", "laravel": "Laravel", "drupal": "Drupal",
              "magento": "Magento", "joomla": "Joomla", "symfony": "Symfony", "codeigniter": "CodeIgniter",
              "cakephp": "CakePHP", "astro": "Astro", "nextdotjs": "Next.js", "nuxtdotjs": "Nuxt", "gatsby": "Gatsby",
              "remix": "Remix", "angular": "Angular", "svelte": "Svelte", "solid": "Solid", "qwik": "Qwik",
              "nestjs": "NestJS", "vuedotjs": "Vue", "preact": "Preact", "react": "React", "express": "Express",
              "vite": "Vite", "node": "Node.js", "php": "PHP", "html5": "HTML"}


# El logotipo de cada tipo de proyecto de Node (el kind de gui-node); los demás, el de Node
NODE_KIND_LOGO = {"Astro": "astro", "Next": "nextdotjs", "Nuxt": "nuxtdotjs", "SvelteKit": "svelte", "Vite": "vite"}


def project_tech(x):
    """El logotipo de con qué está hecho el proyecto x (de gui-proyectos), o None si no se sabe."""
    t = (x or {}).get("tech", "")
    return t if t in LOGO_PATHS else None


def tech_icon(x, size=18):
    """El icono de un proyecto en las listas: el logotipo de con qué está hecho (con su nombre al pasar el ratón) o,
    si no se sabe, el de su tipo o la carpeta."""
    t = project_tech(x)
    img = logo(t, size) if t else kind_icon(x["kind"], size)
    if t:
        img.set_tooltip_text("Hecho con %s" % TECH_NAMES.get(t, t))
    # (en un hueco del mismo ancho para todos, centrado: el de PHP, apaisado, no empuja el nombre)
    box = Gtk.Box(halign=Gtk.Align.START)
    box.set_size_request(int(round(size * 1.3)), -1)
    img.set_halign(Gtk.Align.CENTER)
    box.set_center_widget(img)
    return box


class Hamburger(Gtk.DrawingArea):
    """Icono del menu: tres rayas, algo mas anchas que las del tema, del color del texto."""

    def __init__(self, width=20, height=16):
        super().__init__()
        self.set_size_request(width, height)

    def do_draw(self, cr):
        c = self.get_style_context().get_color(self.get_state_flags())
        cr.set_source_rgba(c.red, c.green, c.blue, c.alpha)
        w, h = self.get_allocated_width(), self.get_allocated_height()
        cr.set_line_width(2)
        cr.set_line_cap(1)  # (extremos redondeados)
        for y in (h / 2 - 5, h / 2, h / 2 + 5):
            cr.move_to(1, round(y) + 0.5)
            cr.line_to(w - 1, round(y) + 0.5)
        cr.stroke()
        return False


class MoreDots(Gtk.DrawingArea):
    """⋮ del visor de arriba: tres puntos redondos, rellenos y blancos (los del tema, en Yaru, son unos cuadraditos)."""

    def __init__(self, width=12, height=20):
        super().__init__(valign=Gtk.Align.CENTER)
        self.set_size_request(width, height)

    def do_draw(self, cr):
        w, h = self.get_allocated_width(), self.get_allocated_height()
        cr.set_source_rgba(1, 1, 1, 1)
        for y in (h / 2 - 6, h / 2, h / 2 + 6):
            cr.arc(w / 2, y, 2.1, 0, 6.2832)
            cr.fill()
        return False


class LinkChevrons(Gtk.DrawingArea):
    """Los chevrones de la barra de estado (web.local >>>>> proyecto): enlazado, en verde, con una onda de
    luz que va de izquierda a derecha; sin enlace, grises y quietos. El paso de uno a otro, fundido."""

    COUNT, STEP, PERIOD, FADE = 5, 9, 1.6, 0.45
    DIM, BRIGHT = (0.10, 0.45, 0.25), (0.19, 0.82, 0.35)

    def __init__(self):
        super().__init__(valign=Gtk.Align.CENTER)
        self.set_size_request((self.COUNT - 1) * self.STEP + 10, 14)
        self.linked, self.level, self.last, self.drawn, self.tick = False, 0.0, None, 0, None
        self.paused = False

    def set_linked(self, linked):
        if linked != self.linked:
            self.linked = linked
            if self.paused:
                # (parados: sin fundido, ya en su color)
                self.level = 1.0 if linked else 0.0
                self.queue_draw()
            self.start()

    def set_paused(self, paused):
        """Con la ventana sin foco, quietos (sin el tick de cada fotograma); al volver, la onda sigue."""
        if paused == self.paused:
            return
        self.paused = paused
        if paused:
            if self.tick is not None:
                self.remove_tick_callback(self.tick)
                self.tick = None
        elif self.linked or self.level > 0:
            self.start()

    def start(self):
        if self.tick is None and not self.paused:
            self.last = None
            self.tick = self.add_tick_callback(self.on_tick)

    def on_tick(self, _w, clock):
        now = clock.get_frame_time() / 1e6
        dt = 0 if self.last is None else min(now - self.last, 0.1)
        self.last = now
        goal = 1.0 if self.linked else 0.0
        step = dt / self.FADE
        self.level = min(goal, self.level + step) if self.level < goal else max(goal, self.level - step)
        # (unos 30 dibujos por segundo bastan para la onda; quieto y sin enlace, se deja de contar)
        if now - self.drawn >= 1 / 30 or self.level == goal:
            self.drawn = now
            self.queue_draw()
        if not self.linked and self.level == 0.0:
            self.tick = None
            return GLib.SOURCE_REMOVE
        return GLib.SOURCE_CONTINUE

    def do_map(self):
        Gtk.DrawingArea.do_map(self)
        if self.linked or self.level > 0:
            self.start()

    def do_draw(self, cr):
        fg = self.get_style_context().get_color(self.get_state_flags())
        gray = (fg.red, fg.green, fg.blue)
        h = self.get_allocated_height()
        t = GLib.get_monotonic_time() / 1e6
        cr.set_line_width(2.2)
        cr.set_line_cap(1)
        cr.set_line_join(1)
        for i in range(self.COUNT):
            # (la onda: cada chevrón, algo después que el de su izquierda)
            wave = 0.5 + 0.5 * math.sin(2 * math.pi * (t / self.PERIOD - i / self.COUNT))
            green = [d + (b - d) * wave for d, b in zip(self.DIM, self.BRIGHT)]
            rgb = [g * (1 - self.level) + c * self.level for g, c in zip(gray, green)]
            alpha = 0.35 + (0.65 * (0.55 + 0.45 * wave) - 0.35) * self.level
            cr.set_source_rgba(rgb[0], rgb[1], rgb[2], alpha)
            x = 3 + i * self.STEP
            cr.move_to(x, h / 2 - 4.5)
            cr.line_to(x + 4.5, h / 2)
            cr.line_to(x, h / 2 + 4.5)
            cr.stroke()
        return False
