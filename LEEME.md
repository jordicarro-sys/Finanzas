# Finanzas JCB: app de iPhone

App nativa (SwiftUI + SwiftData, iOS 17 o superior) — v1.1. Los datos se guardan **solo en el iPhone**.

Pestañas: **Resumen · Ingresos · Gastos (fijos/variables) · Ahorro · Inversiones**

---

## 1. Subir el proyecto a GitHub (una vez)

1. En github.com pulsa **+ → New repository**.
   - Nombre: `finanzas`
   - Elige **Private**.
   - Marca **Add a README file**.
   - Pulsa **Create repository**.
2. Dentro del repositorio: **Add file → Upload files**.
3. Descomprime el ZIP en tu PC y **arrastra todo el contenido** de la carpeta `FinanzasJCB` (no la carpeta en sí) a la página: `Finanzas`, `project.yml`, `.github`, `LEEME.md`.
   - Windows oculta las carpetas que empiezan por punto. Activa *Vista → Mostrar → Elementos ocultos* para ver `.github`.
4. Pulsa **Commit changes**.

> Si `.github` no se sube: **Add file → Create new file**, escribe como nombre `.github/workflows/compilar.yml`, pega el contenido de ese archivo y haz **Commit**.

## 2. Compilar (automático)

- Cada vez que subes cambios, GitHub compila la app. Mira la pestaña **Actions**. Tarda unos 5 minutos.
- Cuando termine con ✅, entra en la ejecución y abajo, en **Artifacts**, descarga **Finanzas-ipa**. Es un zip que contiene `Finanzas.ipa`.
- Si sale ❌, abre el paso **Compilar** o **Mostrar errores**, copia los errores y pásamelos.

## 3. Instalar en el iPhone desde Windows (Sideloadly)

1. Instala **iTunes** e **iCloud** en su versión de la web de Apple, **no la de Microsoft Store**. Sideloadly lo necesita para ver el iPhone.
2. Descarga **Sideloadly** desde sideloadly.io e instálalo.
3. Conecta el iPhone por USB y pulsa *Confiar en este ordenador*.
4. Arrastra `Finanzas.ipa` a Sideloadly, pon tu **Apple ID** y pulsa **Start**.
5. En el iPhone:
   - Ve a *Ajustes → Privacidad y seguridad → Modo de desarrollador* y actívalo. Se reinicia.
   - Ve a *Ajustes → General → VPN y gestión de dispositivos*, toca tu Apple ID y pulsa **Confiar**.

### Renovar cada 7 días
Con un Apple ID gratuito la firma caduca a los 7 días. Vuelve a instalar el mismo `.ipa` con Sideloadly y **los datos se mantienen**. Sideloadly también tiene una opción de auto-refresco por WiFi con el PC encendido.

> Para no perder datos, **no borres la app** del iPhone. Instala siempre encima.

## 4. Primer uso

1. **Resumen → ⚙️**: pon el saldo real de tu cuenta principal. Así fijas el punto de partida.
2. **Ahorro**: entra en *Colchón* y *Ahorro varios*. Añade una aportación con lo que ya tienes, con el interruptor *"Sale de la cuenta principal"* **desactivado**.
3. **Inversiones → +**: registra tus posiciones actuales. Si no quieres que afecten a la cuenta principal, desactiva *"Pagar desde cuenta principal"*.
4. **Gastos → Fijos → +**: añade alquiler, luz, seguros, suscripciones… Cada mes basta con tocarlos para marcarlos como pagados.
5. **Ingresos → +**: nómina, pensión, pensión de orfandad y extras. Los meses siguientes puedes usar *"Copiar ingresos del mes anterior"*.

## Cómo calcula la cuenta principal
Saldo de partida
\+ ingresos
− gastos fijos pagados
− gastos variables
− aportaciones a ahorro (si salen de la principal)
± compras y ventas de inversiones (si salen de la principal o vuelven a ella)

Si en algún momento no cuadra con el banco, usa **⚙️ → Ajustar saldo**.
