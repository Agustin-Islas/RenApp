# Plan de Ejecución — Landing Page v2 RenApp (SaaS Clínico de Alta Conversión)

> **Objetivo:** Landing page en `public_landing_v2/` que comunica de forma concisa y persuasiva una solución de valor para pacientes renales y nefrólogos. Cero jerga técnica de software (sin JWT, IDOR, etc.), hero estilo SaaS de alto impacto con efecto de cortina al scrollear, y navegación fluida.

---

## 0. Setup y Estructura

```
public_landing_v2/
├── index.html          ← Landing completa (HTML semántico + CSS inline + JS nativo)
├── vercel.json         ← {"routes": [{"handle": "filesystem"}]}
└── PLAN.md             ← Este documento de especificación
```

### Recursos Reutilizados (desde `../public_landing/`):
- Logo: `../public_landing/logo.webp`
- Favicon: `../public_landing/favicon.webp`
- Mockups:
  - `../public_landing/mockup/doctor_detalles_paciente_completa.webp` (Panel clínico)
  - `../public_landing/mockup/patient_hoy_principal.webp` (Pantalla paciente)
  - `../public_landing/mockup/patient_hoy_nuevo_cambio.webp` (Nuevo recambio)
  - `../public_landing/mockup/reporte_mensual.webp` (Reporte PDF mensual)

---

## 1. Principios de Diseño y Copywriting

1. **Orientado al Valor Clínico:** Enfoque en beneficios tangibles:
   - Para el **Paciente:** Ahorro de tiempo diario, cero cálculos mentales, tranquilidad ante recambios nocturnos y respaldo médico.
   - Para el **Nefrólogo:** Monitoreo longitudinal continuo, matriz de UF semanal, prevención de sobreexposición a glucosa y reportes estandarizados.
2. **Cero Jerga de Infraestructura:** Se eliminó cualquier mención de *JWT, OAuth2, IDOR, Soft Delete*. En su lugar, se comunica seguridad en términos asistenciales y legales: *Marco Legal Argentino (Leyes 25.326 y 26.529), Consentimiento Explícito y Privacidad Total*.
3. **Hero Estilo SaaS con Efecto Cortina:**
   - Hero centrado con pill de producto, título directo, subtítulo claro y CTAs a la Web y al APK.
   - Showcase de producto dentro de un marco de navegador elegante con tarjetas flotantes de beneficio (*Balance neto automático* y *Matriz de UF en tiempo real*).
   - **Efecto Cortina:** El Hero se mantiene fijo (`position: sticky`), mientras que el contenedor de contenido inferior (`.curtain-wrapper`) sube suavemente cubriéndolo con bordes curvos y sombra profunda antes de continuar el scroll normal.

---

## 2. Secciones de la Página

1. **Navbar Fijo:** Logo + Identificador `DPCA Domiciliaria` + Enlaces de navegación rápida + CTAs. Fondo con efecto `blur` al scrollear.
2. **Hero SaaS (Sticky):** Título de impacto, llamadas a la acción, microcopy de confianza y mockup con métricas clave flotantes.
3. **Franja de Impacto Clínico (Curtain Start):** Métricas comprobadas en tesis (UNS 2026): −50.6% tiempo de carga, 0.0% errores de cálculo, 16× velocidad en UF semanal y reporte en 1 clic.
4. **Por qué RenApp (3 Ejes Clave):** Cálculo automático, seguimiento continuo y reportes sin pérdidas.
5. **Experiencia Dual (Selector de Pestañas):**
   - **Para Pacientes:** Carga en 30 segundos, código cromático de dextrosa (1.5%, 2.3%, 4.25%) y jornada clínica inteligente (corte 05:00 AM).
   - **Para Nefrólogos:** Matriz semanal semántica (UF vs retención), análisis de glucosa, triaje de observaciones de 3 niveles y vinculación voluntaria.
6. **Reportes Oficiales en PDF:** Formato Mes Calendario (hospitalario tradicional) y Cuatrisemanal (bloques de 7 días para Kt/V).
7. **Seguridad y Confidencialidad:** Marco de Leyes 25.326 y 26.529, consentimiento voluntario del paciente y resguardo continuo.
8. **Preguntas Frecuentes (FAQ):** 4 preguntas esenciales explicadas con brevedad y claridad en formato acordeón.
9. **CTA Final + Footer:** Enlaces de contacto, soporte, copyright y aviso clínico médico legal.
[4:00 p.m., 2/12/2026] Agustin: Tuve la reunión con un grupo de nefrólogos del hospital penna. Les gustó la app, respondieron dudas que teníamos sobre como mostrar y calcular los datos, además validarlo la utilidad práctica dem sistema para su uso clínico y aportaron ideas y funcionalidades nuevas que serían valoradas.
Tenemos que documentar esto y luego usarlo para corregir/confirmar convenciones e incorporar a la tesis para aportarle valor. A continuación te detallo la toma de nota que realicé en la reunión:
[4:16 p.m., 2/12/2026] Agustin: 1. Concentraciones: en argentina hay dos marcas principales: fresenius y nefra (a confirmar) amas comparte colores de bolsa y solo difieren en porcentaje de bolsa verde. Fresenius 2,3 y nefra 2,5. Además ví que en el perfil del paciente las concentración quedaron con porcentajes desactualizados.
2. Datos extra que el medico puede aportar al reporte o historia clínica mensual del paciente: peso, presión arterial, UF mensual (calculado automáticamente), anotaciones, firma electrónica para poder validar entre distintas clínicas. 
3. Stock de bolsas que tiene el paciente, para ellos es importante saber cuantas bolsas tiene en todo momento para calcular cuando enviarle más. La idea es: paciente recibe un pedido de bolsas mensual, anota en la app cuantas son usando el recibo que indica la cantidad. Y luego la app en cada cambio que se realiza el paciente descuenta una bolsa. Se debe poder hacer manual también y diferenciar por concentración. Posible alerta de bajo stock hacia los doctores/clínica.
4. Fecha real de creación de un cambio. Para el medico en importante saber si el paciente está cargando los datos a sincrónicamente, porque podría ser una señal de que el paciente inventa cambios que no se hizo. Es importante que el doctor pueda detectar eso.
5. Interesados en posibles alertas de rangos anormales, tendencias peligrosas y alertas por observaciones con palabras/frases claves. Propusieron funcionalidad de adjuntar imagen de la bolsa de drenaje para verificar peritonitis.
6. Agregar al grafico de balance diario mensual una línea continua en el cero, para delimitar positivo y negativo fácilmente.
7. La ultra filtración y retención se calcula como un promedio de los días del rango que se quiere calcular, por ejemplo semanal. Que los totales de los días sean negativos indica una extracción neta de líquido (infusión - drenaje) y un promedio (uf) negativo indica que el paciente extrajo más líquido del que infundió, un promedio positivo indica retención. Hay que ajustar el cálculo actual de esos valores porque tenemos invertido el signo.
[4:17 p.m., 2/12/2026] Agustin: quiero que pases en limpio todo esto y lo documentes en nuestro vault detalladamente para poder usarlo en la corrección y redacción de tesis y código.