# Nox

Un murciélago que vive en el notch del Mac. App nativa en Swift, sin dependencias.

## Compilar y abrir

```bash
./firma.sh    # solo la primera vez: así las versiones nuevas conservan los permisos
./build.sh
./dmg.sh      # opcional: crea Nox.dmg para instalarla
open build/Nox.app
```

Basta con las Command Line Tools de Apple; no hace falta Xcode. Requiere macOS 26 y un Mac con Apple Silicon.

## Qué hace

Nox se esconde detrás del notch cuando no pasa nada. Acerca el cursor y asoma; haz clic y se abre. En Ajustes puedes dejarlo siempre visible. Se cierra solo al apartar el cursor, o al momento si haces clic en otro sitio. Mientras un agente edita, la pestaña de agentes enseña el código que añade y quita, lo haga con sus herramientas o con un comando de terminal (en ese caso, al acabar el comando); con la chincheta se queda abierta. El botón de cada sesión te lleva a su pestaña exacta en Terminal o iTerm, y a la ventana del proyecto en los editores. Al asomar da un toque en el trackpad (se quita en Ajustes).

Sobre una app a pantalla completa, abrir Nox o pulsar sus botones no le quita el teclado: muchos juegos se esconden y dejan la pantalla en negro al perderlo. Solo se lo queda si pulsas donde se escribe o usas el atajo del chat.

- **Inicio**: estado de Nox, siguiente evento o recordatorio, música, procesador, memoria y cacerías de concentración.
- **Permisos y atajos**: en Ajustes ves qué permisos tiene Nox y para qué, y eliges las teclas del chat y del dictado.
- **Chat** (⌃⌥N): Claude con tu plan mediante Claude Code, o con una clave de API guardada en el Llavero. Lee texto, PDF, Word e imágenes.
- **Agentes**: pasos, cambios, permisos, planes y preguntas de Claude Code, Codex y Gemini CLI. En Claude Code también respondes a una sesión (si está trabajando, tu mensaje espera a que acabe) y preparas una tarea nueva en uno de tus proyectos o sobre archivos sueltos, elegidos o arrastrados al notch. Nada se envía hasta que pulsas Intro. La equis quita una sesión de la lista hasta que le vuelvas a escribir; sus permisos siguen saliendo. Se conectan en Ajustes; Codex además pide confiar en los hooks con `/hooks`.
- **Música**: lo que suena en cualquier app, con pausa, saltos, posición y volumen. Usa una interfaz privada de macOS que Apple puede cambiar.
- **Buscar en tus sesiones** (en Agentes): por palabras o con una pregunta, en todo lo hablado con Claude Code. Enseña el trozo, la conversación alrededor y te deja seguirla en Claude o VS Code. Si se lo pides, Claude responde a partir de los trozos que coinciden.
- **Resumen de hoy**: agenda, recordatorios, correo sin leer y lo que hizo Claude Code. Avisa la primera vez que usas el Mac por la mañana (se puede quitar o cambiar la hora en Ajustes) y lo abres cuando quieras desde Inicio.
- **Voz** (⌃⌥D): dicta en cualquier app, pulsando dos veces o manteniendo. También transcribe llamadas y las resume.
- **Palabras y frases** (en Voz): «cálix» se escribe Kayx, y «mi dirección», la dirección entera. Al pulir con Claude van tapadas.
- **«Oye Nox»** (en Voz, apagado de serie): órdenes y preguntas sin tocar nada, con respuesta en voz alta. Usa el micrófono del Mac, no el de los auriculares. Se calla con la pantalla apagada, al dictar o durante una llamada. En Ajustes eliges la voz: usa la mejor en español que tengas, y las «mejoradas» y «premium» se descargan gratis en Ajustes del Sistema, Accesibilidad, Contenido leído.
- **Correo**: lee y resume la bandeja de Mail y prepara borradores. Nunca envía.
- **GitHub**: tus pull requests y las que te toca revisar, solo lectura, con la sesión de `gh`.
- **Tu día**: el mes entero con tus eventos y recordatorios. Pulsa un día para ver lo que hay o apuntar algo («dentista a las 17:00»; sin hora, a las 9). Avisa antes de cada reunión.
- **Archivos**: guardar a mano, preguntar, mandar a la Papelera y ordenar Descargas, con deshacer.
- **Cueva**: niveles, comida, luciérnagas, un armario con 16 colores y 28 accesorios (uno en cada sitio, hasta siete a la vez; algunos se desbloquean al subir de nivel) y los objetos que trae de cazar.

Órdenes sin IA: `abre Safari`, `recuérdame llamar a Ana a las 17:00`, `caza 25`, `volumen 40`, `modo oscuro`, `ordena mis descargas`, `¿cómo está mi Mac?`, `¿qué tengo mañana?`, `resumen de hoy`, `busca en mis sesiones envío`

## Datos

Todo está en `~/Library/Application Support/Nox`. Para proponerte proyectos, Nox lee del historial de Claude Code solo la ruta de cada carpeta. Al buscar o preparar el resumen sí lee las conversaciones, pero se quedan en memoria: no guarda ninguna copia. Con «Oye Nox» activado, lo que oye se convierte en texto en el Mac y se olvida; solo sale lo que preguntas después de llamarlo. Tus respuestas llegan a la sesión por un hook `Stop` que espera en segundo plano; en scripts (`claude -p`) no se activa. Para enseñarte lo que cambia un comando de terminal, el hook guarda en `espejo/` una copia de los archivos de texto del proyecto (hasta 4000, de menos de 300 KB, sin archivos ocultos ni claves); se borra al cerrar la sesión; las de sesiones que se cerraron sin avisar, al abrir Nox pasado un día. La voz se transcribe en el Mac y el audio no se guarda. Se envía a Anthropic lo que escribes a Claude, los archivos que adjuntas, los correos que pides resumir o responder, el texto de las llamadas al resumirlas y el dictado si activas que Claude lo pula. GitHub se consulta con `gh`. Antes de cambiar los ajustes de un agente se guarda una copia en `copias/`.

## Pruebas

Usa siempre carpetas de prueba:

```bash
D=$(mktemp -d); mkdir "$D/dl"
N=build/Nox.app/Contents/MacOS/Nox
NOX_HOME=$D NOX_DOWNLOADS=$D/dl NOX_CLAUDE_SETTINGS=$D/s.json $N --selftest
NOX_HOME=$D NOX_CLAUDE_SETTINGS=$D/s.json $N --hooktest
NOX_HOME=$D NOX_CLAUDE_SETTINGS=$D/s.json $N --snapshot "$D/capturas"
NOX_HOME=$D $N --film "$D/transiciones"   # con --medir solo cuenta fotogramas
NOX_HOME=$D $N --voicetest audio.aiff
NOX_HOME=$D $N --eartest audio.aiff         # «Oye Nox»; con NOX_RITMO=1, a velocidad real
NOX_HOME=$D NOX_PROJECTS=~/.claude/projects $N --sesiones   # cuánto tarda en leer tu historial
NOX_HOME=$D $N --plenatest                  # sobre lo que tengas delante: quién tiene el teclado al abrir, pulsar y escribir
NOX_HOME=$D $N --claudetest                 # con Claude de verdad y datos inventados
NOX_HOME=$D $N --musictest                 # con --control pausa y salta lo que suene
```

El proyecto se inspira en la idea de [Coucou](https://github.com/Louis-CFM/coucou), sin usar su código, personajes, iconos ni sonidos.
