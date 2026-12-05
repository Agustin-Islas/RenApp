# Plan Maestro de Desarrollo y Evolución Clínica — Landing Page RenApp

**Proyecto:** RenApp — Sistema de información para el seguimiento de Diálisis Peritoneal Continua Ambulatoria (DPCA)  
**URL auditada:** `https://renapp-nine.vercel.app/`  
**Estándar de diseño objetivo:** *Clinical Precision & Medical Minimalism*  
**Fuentes de referencia:** Documentación técnica de RenApp (`Principios de Diseño UI-UX.md`, `Panel medico y visualizacion clinica.md`, `Mision usuarios y alcance.md`) y Tesis de Licenciatura en Ciencias de la Computación (UNS, 2026).

---

## 1. Diagnóstico Integral de la Landing Actual

Tras auditar el código, la estructura visual y el contenido de `renapp-nine.vercel.app` en contraste con la tesis de grado y los documentos de arquitectura, se identifican cuatro áreas críticas de mejora que hoy separan a la página de una plataforma médica profesional:

### 1.1. Inconsistencias Clínicas y Funcionales en el Contenido Actual
1. **Error de signo aritmético en la ilustración del Hero (Crítico):**
   * En el bloque gráfico del Hero se ilustra un cuaderno con dos intercambios donde el drenaje supera a la infusión: `Entrada: 2000 -> Salida: 2300` ($-300\text{ ml}$) y `metí 2000 - saqué 2150` ($-150\text{ ml}$). En el cuaderno aparece la duda del paciente: `Total = +450? 🤷`.
   * Sin embargo, en la tarjeta digital que representa a RenApp al lado derecho, el resultado exhibido también es **`+450`** en lugar de **`-450 ml`** (o chip semántico `[ UF ] 450 ml`).
   * **Impacto:** Contradice la convención clínica local documentada en la Sección 3.1.4 de la tesis ($\text{Balance} = \text{Infusión} - \text{Drenaje}$, donde un valor negativo $\le 0\text{ ml}$ indica ultrafiltración efectiva y un valor positivo $> 0\text{ ml}$ alerta sobre retención hídrica). Un nefrólogo que observe `+450` interpretará retención de líquido.
2. **Mecanismo de vinculación médico-paciente desactualizado:**
   * En la tarjeta *"Para el Nefrólogo -> Gestión Simple"*, el texto afirma: *"Vincular nuevos pacientes toma segundos mediante códigos únicos de asociación"*.
   * **Impacto:** Según el modelo de dominio formalizado en el Capítulo 4 (Sección 4.5) y el Apéndice A de la tesis, la vinculación opera mediante **solicitudes formales por DNI o correo electrónico (`PatientInvitation`) con consentimiento informado explícito del paciente y auditoría inmutable (`LinkAudit`)**. Mencionar el flujo real de consentimiento eleva sustancialmente el prestigio institucional de la plataforma.
3. **Omisión de los diferenciales clínicos más potentes del sistema:**
   * La landing actual no menciona la **Jornada Clínica con corte a las $05:00\text{ hs}$ (Inversión de Paradigma Temporal)** para cambios nocturnos, el análisis de **Carga Osmótica de Glucosa** ($\text{ml/bolsa}$ según concentración $1.5\%$, $2.3\%$ y $4.25\%$) para cuidar la membrana peritoneal, el **Clasificador Léxico de Severidad** en observaciones (detección temprana de signos de peritonitis como turbidez o dolor abdominal), ni la dualidad de **Reportes PDF (Mes Calendario vs. Cuatrisemanal de $28\text{ días}$)**.

### 1.2. Tono Comunicacional ("SaaS Genérico" vs. "Rigor Nefrológico")
* Expresiones actuales como *"Impecable hasta en el último pixel"* o *"Optimizamos el flujo para que cargar datos sea un placer"* responden a plantillas comerciales de software de consumo masivo.
* En informática médica —donde el paciente convive con fatiga crónica (*treatment burnout*) y el médico busca precisión diagnóstica— el discurso debe centrarse en **seguridad del paciente, reducción de carga cognitiva, trazabilidad longitudinal y preservación de la membrana peritoneal**.

### 1.3. Desaprovechamiento de la Evidencia Empírica (Capítulo 6 de la Tesis)
* La página afirma que el seguimiento manual es lento y propenso a errores, pero no exhibe las métricas reales validadas en el estudio comparativo: **reducción del $50.6\%$ en el tiempo de carga diaria**, **$0.0\%$ de errores de transcripción**, **cálculo de UF semanal $16\times$ más rápido ($7.5\text{ s}$ vs. $120\text{ s}$)** y **reducción del $83.6\%$ en búsqueda histórica**.

### 1.4. Fricción en la Distribución del APK y Llamados a la Acción (CTAs)
* La barra de navegación superior carece de botones de acción en su extremo derecho.
* El botón *"Descargar APK"* redirige directamente a la página técnica de *GitHub Releases* (`github.com/Agustin-Islas/RenApp/releases`). Para un paciente adulto mayor (perfil prevalente en DPCA, como el participante P2 de $67\text{ años}$ en la tesis), la interfaz de GitHub resulta intimidante y confusa.

---

## 2. Sistema de Diseño Web: "Clinical Precision"

Para alinear la landing page con el documento `Principios de Diseño UI-UX.md` y el `ADR 0005`, se deben reemplazar los efectos decorativos difusos (*blobs* de fondo y sombras pesadas) por una estética **Medical Minimalism**.

### 2.1. Paleta de Colores Semántica y Tokens CSS

```css
:root {
  /* Superficies (Reducción de fatiga visual) */
  --bg-medical-slate: #F8FAFC;      /* Fondo principal en lugar de blanco puro */
  --bg-surface-elevated: #FFFFFF;   /* Superficie de tarjetas y paneles */
  --bg-surface-subtle: #F1F5F9;     /* Fondos secundarios y cabeceras de tablas */
  --border-clinical: #E2E8F0;       /* Bordes sutiles de alta definición (1px) */

  /* Identidad y Acciones Principales */
  --primary-clinical-blue: #005EB8; /* Azul médico principal (confianza y seguridad) */
  --primary-blue-hover: #004B93;
  --primary-blue-subtle: #EBF4FF;

  /* Éxito y Ultrafiltración Efectiva */
  --clinical-teal: #00A3AD;         /* Procesos completados / acento secundario */
  --uf-chip-bg: #E8F5E9;            /* Verde menta pastel (ADR 0005: UF efectiva) */
  --uf-chip-text: #1B5E20;

  /* Alertas y Retención Hídrica */
  --retention-chip-bg: #FBE9E7;     /* Terracota suave anti-pánico (ADR 0005: Retención) */
  --retention-chip-text: #BF360C;
  --warning-amber: #D97706;         /* Nivel 2 Severidad: Advertencia / Mecánico */
  --critical-red: #DC2626;          /* Nivel 1 Severidad: Crítico / Sospecha infecciosa */

  /* Semántica Farmacológica de Dextrosa */
  --dextrose-15-bg: #FEF9C3;        /* 1.5% Amarilla - Baja osmolaridad */
  --dextrose-15-border: #EAB308;
  --dextrose-23-bg: #DCFCE7;        /* 2.3% Verde - Osmolaridad intermedia */
  --dextrose-23-border: #22C55E;
  --dextrose-425-bg: #FEE2E2;       /* 4.25% Roja - Alta osmolaridad (Hipertónica) */
  --dextrose-425-border: #EF4444;

  /* Tipografía de Alto Contraste */
  --text-primary: #0F172A;          /* Slate 900 - Contraste AAA */
  --text-secondary: #334155;        /* Slate 700 - Lectura descansada */
  --text-muted: #64748B;            /* Slate 500 - Metadatos y subtítulos */
}
```

### 2.2. Tipografía y Legibilidad Clínica
* **Familia tipográfica única:** `Inter` (Google Fonts), eliminando combinaciones innecesarias.
* **Tamaño base:** Mínimo `16px` (`1rem`) en cuerpo de texto general y `18px` (`1.125rem`) en párrafos introductorios, contemplando que una alta proporción de pacientes en DPCA presenta disminución de agudeza visual por retinopatía diabética.
* **Números tabulares obligatorios:** Aplicar `font-variant-numeric: tabular-nums;` en todas las cifras clínicas (volúmenes en $\text{ml}$, porcentajes de dextrosa, métricas de tiempo y tablas comparativas) para garantizar alineación vertical estricta.

### 2.3. Morfología de Componentes e Iconografía
* **Bordes (`border-radius`):** Estandarizar a `8px` para botones, chips e inputs, y `16px` para tarjetas contenedoras y marcos de capturas, respetando la regla definida en `Principios de Diseño UI-UX.md`.
* **Sombras tonales:** Sustituir los resplandores de color grandes por sombras clínicas limpias: `0 4px 20px -2px rgba(15, 23, 42, 0.06), 0 1px 3px 0 rgba(15, 23, 42, 0.04)`.
* **Iconografía:** Reemplazar `Material Symbols Outlined` por **Phosphor Icons** (`@phosphor-icons/web`), logrando coherencia visual absoluta con el frontend desarrollado en Flutter (`PhosphorIconsRegular.heartbeat`, `PhosphorIconsRegular.stethoscope`, etc.).

---

## 3. Nueva Arquitectura de Información (Sección por Sección)

Se propone reestructurar la página en **9 bloques estratégicos** que guían tanto al paciente/cuidador como al médico nefrólogo e instituciones de salud:

### Sección 1: Navbar Fijo de Precisión (`Sticky Header`)
* **Izquierda:** Logo de RenApp + Badge sutil: `DPCA Domiciliaria`.
* **Centro (Enlaces de navegación):**
  1. *El Problema Clínico* (`#problema`)
  2. *Para Pacientes* (`#pacientes`)
  3. *Panel Nefrológico* (`#nefrologos`)
  4. *Evidencia y Seguridad* (`#evidencia`)
* **Derecha (CTAs visibles en todo momento):**
  * Botón secundario (`outline`): **Descargar App Android** (abre modal asistido o descarga directa del `.apk` con instrucciones simples).
  * Botón primario (`#005EB8`): **Ingresar a RenApp Web** $\rightarrow$ `https://renapp-5b81e.web.app`.

### Sección 2: Hero Section Rediseñado y Clínicamente Exacto
* **Etiqueta superior (Pill):** `🏥 Sistema de Información para Diálisis Peritoneal Continua Ambulatoria (DPCA)`
* **Título Principal (`H1`):** *Del registro manual en papel a un seguimiento nefrológico seguro, trazable y sin errores.*
* **Subtítulo:** *RenApp alivia la carga diaria del paciente renal domiciliario automatizando el cálculo de balances hídricos, y brinda al equipo médico paneles longitudinales de ultrafiltración, exposición a glucosa y reportes clínicos estandarizados.*
* **CTAs Principales:**
  * Primario: `Acceder a la Plataforma Web` (para pacientes y médicos desde navegador).
  * Secundario: `Descargar APK para Android` (acompañado de micro-copy: *Gratuita • Sin publicidad • Independiente de marcas comerciales*).
* **Corrección del Componente Visual Comparativo (Derecha del Hero):**
  * **Tarjeta Izquierda (Planilla de Papel):** Muestra las anotaciones manuscritas tachadas (`Infusión: 2000 ml`, `Drenaje: 2300 ml`, `18h - Verde: 2000 / 2150`, `00:30 hs - ¿En qué día lo anoto?`, `Total = +450? 🤷 Error de signo`).
  * **Tarjeta Derecha (Interfaz RenApp):** Muestra una tarjeta clínica limpia correspondiente a la **Jornada Clínica del Lunes 4**, con sus cambios identificados con chips cromáticos ($1.5\%$ amarillo, $2.3\%$ verde), badge de turno nocturno (`🌙 00:30 hs incluido en la jornada`), balance neto total exacto **`-450 ml`** y el chip semántico verde menta **`🟢 [ UF Efectiva ] 450 ml`**.

### Sección 3: Franja de Evidencia Empírica y Validación Académica (Nuevo Bloque)
Ubicada inmediatamente debajo del Hero para construir autoridad instantánea con los datos del Capítulo 6 de la tesis:
* **4 Indicadores Clave (KPI Cards con `tabular-nums`):**
  1. **`-50.6%` en Tiempo de Carga Diaria:** Registro de los $4$ cambios diarios en $1\text{ min } 42\text{ s}$ frente a $3\text{ min } 28\text{ s}$ en planilla de papel.
  2. **`0.0%` Errores de Transcripción:** Eliminación de omisiones y errores de signo aritmético mediante validación de rangos clínicos.
  3. **`16x` Más Rápido en UF Semanal:** Consolidación automática en $7.5\text{ segundos}$ frente a $2\text{ minutos}$ de cálculo manual (donde el papel registra hasta $50\%$ de error aritmético).
  4. **`-83.6%` en Búsqueda Histórica:** Acceso inmediato e indegradable a meses previos frente a la revisión de carpetas físicas deterioradas.
* **Nota de respaldo institucional:** *Desarrollado y evaluado en el marco de una Tesis de Licenciatura en Ciencias de la Computación — Departamento de Ciencias e Ingeniería de la Computación, Universidad Nacional del Sur (UNS).*

### Sección 4: El Problema Real en DPCA — Comparativa Estructural
Sustituir la lista breve actual por una comparativa clínica rigurosa basada en la Tabla 2.1 de la tesis:
* **Columna 1: Planilla en Papel Fotocopiada** (Sobrecarga cognitiva 4 veces al día, errores de signo en $\text{Infusión} - \text{Drenaje}$, deterioro físico del papel, notas de alarma perdidas en los márgenes, tiempo médico desperdiciado sumando en consulta).
* **Columna 2: Ecosistemas Corporativos Cerrados** (Cautivos de cicladoras nocturnas DPA propietarias, inaccesibles para el paciente de DPCA manual ambulatoria en centros regionales).
* **Columna 3: El Estándar RenApp** (Enfoque exclusivo en DPCA manual domiciliaria, 100% independiente de hardware, cálculo en tiempo real de balance parcial, diario y UF semanal, y exportación directa para la Historia Clínica).

### Sección 5: Experiencia Dual Conmutable (Paciente vs. Nefrólogo)
En lugar de mostrar solo dos bloques estáticos, estructurar una sección clara que destaque las herramientas específicas de cada actor:

#### Bloque A: Para el Paciente y su Entorno Familiar (Foco en Autocuidado sin Fricción)
* **Inversión de Paradigma Temporal (Jornada Clínica $05:00\text{ AM}$):** Explicación visual de cómo el último cambio realizado de madrugada (entre las $00:00$ y las $04:59\text{ hs}$) se agrupa automáticamente en la jornada clínica del día anterior, respetando el descanso del paciente sin desfasar sus $4$ cambios diarios.
* **Selectores Cromáticos Estándar de Dextrosa:** Chips táctiles grandes para bolsas de **$1.5\%$ (Amarilla)**, **$2.3\%$ (Verde)**, **$4.25\%$ (Roja)** y soporte para concentraciones personalizadas.
* **Prevención de Errores y Modo Lectura:** Teclados numéricos validados y cálculos automáticos sin requerir sumas mentales bajo estados de fatiga o baja visión.
* **Imagen asociada:** `mockup/patient_hoy_principal.webp` y `mockup/patient_hoy_nuevo_cambio.webp`.

#### Bloque B: Para el Médico Nefrólogo y Enfermería Peritoneal (Foco en Decisión Clínica)
Basado íntegramente en `Panel medico y visualizacion clinica.md`:
* **Matriz Semanal de Ultrafiltración y Retención (`ADR 0005`):** Visualización mensual dividida en $4$ semanas con chips semánticos (`🟢 [ UF ]` vs. `🟠 [ Retención ]` en magnitud absoluta $\text{ml/día}$), calculada exclusivamente sobre **jornadas clínicas cerradas** para evitar sesgos estadísticos.
* **Gráfica Analítica 1 — Balance Total Diario con *Drill-down*:** Barras de extracción (verde) y retención (rojo) con línea de media mensual. Al tocar una barra anómala, el panel se desplaza automáticamente al desglose de recambios de ese día.
* **Gráfica Analítica 2 — Carga de Glucosa y Eficacia Osmótica:** Gráfico de anillo con el total mensual de bolsas e indicadores de **rendimiento osmótico promedio ($\pm X\text{ ml/bolsa}$)** por cada concentración ($1.5\%$, $2.3\%$, $4.25\%$) para monitorear la preservación de la membrana peritoneal a largo plazo.
* **Línea de Tiempo de Observaciones y Triaje Léxico (`ObservationsTimelinePanel`):** Acceso directo mediante ícono de estetoscopio que filtra notas no vacías y las prioriza según severidad clínica:
  * 🔴 **Nivel 1 (Crítico):** Términos asociados a sospecha de peritonitis infecciosa (*líquido turbio, dolor abdominal, fiebre, hemático*).
  * 🟡 **Nivel 2 (Advertencia):** Incidencias mecánicas o de drenaje (*fibrina, drenaje lento, catéter*).
  * 🔵 **Nivel 3 (Informativo):** Notas de rutina.
* **Imagen asociada:** `mockup/doctor_detalles_paciente_completa.webp` en contenedor de alta resolución con puntos de interés (*hotspots* o leyendas numeradas).

### Sección 6: Interoperabilidad Pragmática — Doble Estándar de Reportes PDF
Destacar el valor de `mockup/reporte_mensual.webp` explicando por qué RenApp ofrece **dos modalidades de exportación**:
1. **Reporte de Mes Calendario ($28\text{ a }31\text{ días}$):** Idéntico a la planilla física hospitalaria, ideal para archivo administrativo y control de insumos mensuales.
2. **Reporte Nefrológico Cuatrisemanal ($28\text{ días}$ / $4\text{ semanas}$):** Estandarizado en bloques estrictos de $7\text{ días}$ para evaluar la adecuación dialítica ($Kt/V$ y cinética peritoneal) con subtotales semanales comparables, encabezado institucional y espacio para firma y sello médico.

### Sección 7: Arquitectura de Seguridad, Privacidad y Marco Normativo (Nuevo Bloque)
Un bloque indispensable para generar confianza en médicos y centros de diálisis:
* **Cumplimiento Normativo Nacional:** Diseño alineado con la **Ley 25.326** (Protección de Datos Personales) y la **Ley 26.529** (Derechos del Paciente, Historia Clínica y Consentimiento Informado).
* **Consentimiento Informado Bidireccional y Auditoría (`LinkAudit`):** El médico solo puede acceder al historial tras una invitación formal aceptada voluntariamente por el paciente, quedando cada evento registrado de forma inmutable.
* **Seguridad Zero-Trust y Aislamiento de Datos:** Autenticación delegada OAuth2 / JWT (Supabase Auth + Spring Security Resource Server), validación estricta de propiedad del dato (*Ownership Check* anti-IDOR) y baja lógica (*Soft Delete*) para impedir la pérdida accidental de registros clínicos.

### Sección 8: Preguntas Frecuentes (FAQ Clínico-Operativo)
Resuelve objeciones habituales antes del registro:
1. *¿RenApp tiene algún costo para el paciente o el centro de diálisis?*
2. *¿Qué ocurre si realizo mi último cambio de bolsa después de la medianoche?* (Explicación de la ventana de corte de las $05:00\text{ AM}$).
3. *¿Cómo comparto mis registros con mi médico si mi centro aún utiliza historia clínica en papel?* (Explicación de los reportes PDF a un clic).
4. *¿Quién puede ver mis datos médicos y cómo vinculo a mi nefrólogo?*
5. *¿Reemplaza el contacto de urgencia con mi unidad de diálisis?*

### Sección 9: CTA Institucional, Guía de Instalación Android y Footer con Disclaimer Médico
* **Modal o guía clara para descarga de APK:** En lugar de enviar al usuario sin contexto a GitHub, ofrecer un botón de descarga directa al archivo `.apk` de la última versión estable, acompañado de $3$ pasos ilustrados ("1. Descargar archivo", "2. Permitir instalación segura", "3. Abrir RenApp") o el acceso directo a la Web App desde cualquier celular o computadora sin instalar nada.
* **Disclaimer Médico Ético (Pie de página):**
  > *"Aviso Clínico: RenApp es un sistema de información y soporte al registro domiciliario de Diálisis Peritoneal Continua Ambulatoria (DPCA) desarrollado con fines asistenciales y académicos. No constituye un dispositivo médico certificado ni reemplaza el juicio clínico profesional. Ante signos de alarma como líquido peritoneal turbio, dolor abdominal o fiebre, el paciente debe comunicarse de inmediato con su centro de nefrología o guardia médica."*

---

## 4. Guía de Copywriting Clínico: Tabla de Transformación

A continuación se detalla el reemplazo exacto de los textos actuales por formulaciones con precisión médica:

| Ubicación Actual | Copy Actual (En `renapp-nine.vercel.app`) | Copy Clínico Propuesto (Estándar RenApp) | Justificación Clínica / UX |
| :--- | :--- | :--- | :--- |
| **Hero Visual** | `Total = +450?` $\rightarrow$ App: `+450` | Cuaderno: `Total = +450? 🤷` $\rightarrow$ RenApp: `-450 ml` con chip `🟢 [ UF Efectiva ] 450 ml` | Corrige el error de signo según la convención $\text{Infusión} - \text{Drenaje}$ documentada en la tesis. |
| **Sección Problema** | *"El seguimiento no debería ser manual en 2026"* | *"La precisión del tratamiento domiciliario no puede depender de hojas sueltas"* | Enfoca el problema en la continuidad del cuidado nefrológico y la carga del tratamiento (*treatment burden*). |
| **Beneficios Nefrólogo** | *"Vincular nuevos pacientes toma segundos mediante códigos únicos de asociación."* | *"Vinculación ética mediante invitación por DNI o correo con consentimiento explícito del paciente y trazabilidad auditada."* | Refleja la arquitectura real (`PatientInvitation` + `LinkAudit`) y transmite respaldo legal (Ley 26.529). |
| **Beneficios Nefrólogo** | *"Evolución del balance diario y UF. Detección visual rápida de anomalías."* | *"Monitoreo de balance diario, matriz de UF semanal y eficacia osmótica ($\text{ml/bolsa}$) según carga de glucosa ($1.5\%$, $2.3\%$, $4.25\%$).*" | Incorpora las métricas que realmente le importan al especialista para preservar la membrana peritoneal. |
| **Sección Funcionalidades** | *"Impecable hasta en el último pixel"* | *"Diseñado para la rutina real del paciente renal domiciliario"* | Sustituye un eslogan de diseño comercial por empatía clínica y usabilidad centrada en el paciente. |
| **Registro de Cambios** | *"Optimizamos el flujo para que cargar datos sea un placer, no una tarea."* | *"Carga asistida en dos pasos que reduce a la mitad el tiempo de registro y elimina el error de cálculo manual."* | Respaldado empíricamente por el estudio comparativo ($102.5\text{ s}$ vs. $207.5\text{ s}$). |
| **Reportes PDF** | *"Genera automáticamente un PDF mensual estructurado exactamente igual a la planilla física."* | *"Exportación dual en PDF: formato Mes Calendario para control administrativo y formato Cuatrisemanal ($28\text{ días}$) para evaluación de adecuación dialítica."* | Diferencia las dos modalidades reales del servicio de reportes de RenApp (Sección 4.8 y 5.7 de la tesis). |

---

## 5. Mejoras de Interactividad, Accesibilidad y Rendimiento Técnico

### 5.1. Componentes Interactivos Funcionales (No Distractivos)
Siguiendo el principio 7 de `Principios de Diseño UI-UX.md` (*"Las animaciones deben guiar el ojo del usuario, no distraerlo"*):
1. **Conmutador Interactivo en la Sección del Panel Médico:**
   * Replicar en la landing el `SegmentedButton` real de la aplicación (`[ 📈 Balance Total Diario ]` vs. `[ 🍩 Carga de Glucosa ]`) para que el médico visitante pueda alternar entre la explicación de la gráfica de barras de UF y la gráfica de anillo de eficacia osmótica.
2. **Simulador Visual de Jornada Clínica ($05:00\text{ AM}$):**
   * Un pequeño componente visual de línea de tiempo donde se observe cómo los $4$ recambios ($07:30$, $12:30$, $18:00$ y $00:30\text{ hs}$) quedan consolidados bajo la misma fecha clínica sin fragmentar el balance del día.
3. **Lightbox Accesible con Leyendas Clínicas:**
   * El modal de ampliación de imágenes actual (`Vista ampliada`) debe incluir un pie de imagen descriptivo (`caption`) y botones de cierre con alto contraste y soporte para tecla `Escape`.

### 5.2. Accesibilidad Médica (WCAG 2.1 Nivel AA/AAA)
* **Contraste cromático:** Verificar que ningún texto informativo utilice grises claros sobre `#F8FAFC`. El ratio de contraste mínimo debe ser $4.5:1$ en textos normales y $7:1$ en indicadores numéricos.
* **Independencia del color:** Al igual que en la app (donde se usan etiquetas `[ UF ]` y `[ Retención ]` además del verde y terracota), en la landing todo indicador cromático debe ir acompañado de ícono y etiqueta textual para usuarios con daltonismo o baja visión.
* **Áreas de toque (`Touch Targets`):** Todos los botones y enlaces en vista móvil deben tener una altura mínima de `48px` con separación adecuada para pacientes con temblor fino o neuropatía periférica.

### 5.3. SEO Técnico y Metadatos Estructurados (Schema.org)
Incorporar en el `<head>` del documento JSON-LD con esquema dual (`MedicalWebPage` y `SoftwareApplication`):
* Palabras clave objetivo: *Diálisis Peritoneal Continua Ambulatoria, DPCA, registro digital diálisis peritoneal, ultrafiltración, nefrología Argentina, monitoreo remoto diálisis*.
* Etiquetas OpenGraph (`og:title`, `og:description`, `og:image`) optimizadas para que, al compartir el enlace por WhatsApp o LinkedIn entre colegas nefrólogos o pacientes, se previsualice una tarjeta clínica profesional.

---

## 6. Roadmap de Implementación (Plan de Trabajo en 4 Fases)

### Fase 1: Corrección Clínica y Fundamentos Visuales (Prioridad Inmediata)
- [ ] **Tarea 1.1:** Corregir la ilustración CSS del Hero cambiando `+450` por `-450 ml` e incorporando el chip semántico `🟢 [ UF Efectiva ] 450 ml` y el badge de recambio nocturno (`00:30 hs`).
- [ ] **Tarea 1.2:** Definir las variables CSS del Design System (`#F8FAFC`, `#005EB8`, `#00A3AD`, `#E8F5E9`, `#FBE9E7`), configurar la fuente `Inter` con `tabular-nums` y migrar la librería de íconos a **Phosphor Icons**.
- [ ] **Tarea 1.3:** Eliminar los *blobs* decorativos difusos del fondo y estandarizar los `border-radius` a `8px` y `16px` con bordes limpios de `1px solid #E2E8F0`.
- [ ] **Tarea 1.4:** Incorporar los botones de acción (`Ingresar a Web App` y `Descargar APK`) en el extremo derecho del Navbar fijo.

### Fase 2: Reestructuración de Contenidos y Evidencia de Tesis
- [ ] **Tarea 2.1:** Maquetar la nueva **Franja de Evidencia Empírica** bajo el Hero con las $4$ métricas validadas ($-50.6\%$ tiempo de carga, $0.0\%$ errores de transcripción, $16\times$ velocidad en UF semanal, $-83.6\%$ búsqueda histórica) y la mención a la Tesis de Grado (UNS).
- [ ] **Tarea 2.2:** Actualizar todos los textos según la **Tabla de Transformación de Copywriting Clínico** (Sección 4 de este plan), corrigiendo la explicación de vinculación por DNI/email con consentimiento informado.
- [ ] **Tarea 2.3:** Desarrollar la subsección explicativa de la **Inversión de Paradigma Temporal (Jornada Clínica con corte a las $05:00\text{ hs}$)** dentro del bloque del paciente.
- [ ] **Tarea 2.4:** Expandir la sección del **Panel del Nefrólogo** detallando la Matriz Semanal (`ADR 0005`), la Gráfica de Carga Osmótica de Glucosa ($\text{ml/bolsa}$), el Triaje Léxico de Observaciones (Niveles 1, 2 y 3) y el doble reporte PDF ($28$ vs. $30\text{ días}$).

### Fase 3: Confianza Institucional, FAQ y Flujo de Descarga
- [ ] **Tarea 3.1:** Crear la nueva sección de **Seguridad, Privacidad y Marco Normativo** (Leyes 25.326 y 26.529, OAuth2/JWT, control por *Ownership* y auditoría `LinkAudit`).
- [ ] **Tarea 3.2:** Implementar el acordeón de **Preguntas Frecuentes (FAQ Clínico-Operativo)** y el **Disclaimer Médico Ético** en el pie de página.
- [ ] **Tarea 3.3:** Reemplazar el enlace crudo a GitHub Releases por un **Modal de Descarga Asistida para Android** (con enlace directo al activo `.apk` y pasos claros para el paciente) junto al acceso inmediato a la Web App.

### Fase 4: Accesibilidad, SEO y Validación Final (QA)
- [ ] **Tarea 4.1:** Auditar contrastes de color (estándar WCAG AA/AAA), tamaños mínimos de fuente (`16px`) y áreas táctiles (`48px`) en dispositivos móviles.
- [ ] **Tarea 4.2:** Agregar metadatos OpenGraph y datos estructurados `JSON-LD` (`SoftwareApplication` + `MedicalWebPage`).
- [ ] **Tarea 4.3:** Verificar tiempos de carga (Lighthouse Performance & Accessibility $> 95$) y probar todos los enlaces externos (`renapp-5b81e.web.app`, descarga de APK y canales de soporte).