const { app, BrowserWindow } = require('electron');
const path = require('node:path');
let window;
app.whenReady().then(() => {
  window = new BrowserWindow({ webPreferences: { sandbox: true, nodeIntegration: false } });
  window.loadFile(path.join(__dirname, 'Editor.html'));
});
app.on('window-all-closed', () => app.quit());
