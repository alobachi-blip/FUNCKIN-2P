package funkin.compat;

/**
 * VSync mode for the game window.
 * Compatibility shim when lime.ui.WindowVSyncMode is not available (e.g. Lime 8.3.1).
 */
enum WindowVSyncMode
{
  OFF;
  ON;
  ADAPTIVE;
}
