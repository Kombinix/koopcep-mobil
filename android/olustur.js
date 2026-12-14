// KoopCep Android (TWA) projesini Bubblewrap şablonundan üretir. Kullanım: node olustur.js <hedef-klasor> <alan-adi> <paket-adi> <surum-kodu> <surum-adi>
const path = require('path');
const { TwaManifest, TwaGenerator, ConsoleLog } = require(path.join(__dirname, 'gen/node_modules/@bubblewrap/core'));
const [target, host, packageId, code, version] = process.argv.slice(2);
const ikon = 'http://127.0.0.1:8765';
const m = new TwaManifest({
  packageId, host,
  name: 'KoopCep', launcherName: 'KoopCep',
  display: 'standalone',
  themeColor: '#1D4ED8', themeColorDark: '#1D4ED8',
  navigationColor: '#FFFFFF', navigationColorDark: '#000000',
  navigationDividerColor: '#FFFFFF', navigationDividerColorDark: '#000000',
  backgroundColor: '#EEF3FB',
  enableNotifications: true,
  startUrl: '/',
  iconUrl: ikon + '/icon-512.png',
  maskableIconUrl: ikon + '/icon-512-maskable.png',
  monochromeIconUrl: ikon + '/badge-96.png',
  splashScreenFadeOutDuration: 300,
  signingKey: { path: '/home/claude/kc-android/imza/koopcep-demo.keystore', alias: 'koopcep' },
  appVersionCode: Number(code), appVersion: version,
  shortcuts: [],
  generatorApp: 'bubblewrap-cli',
  webManifestUrl: 'https://' + host + '/manifest.webmanifest',
  fallbackType: 'customtabs',
  features: {},
  alphaDependencies: { enabled: false },
  enableSiteSettingsShortcut: true,
  isChromeOSOnly: false, isMetaQuest: false,
  fullScopeUrl: 'https://' + host + '/',
  minSdkVersion: 23,
  orientation: 'default',
  fingerprints: [], additionalTrustedOrigins: [], retainedBundles: [],
  protocolHandlers: [], fileHandlers: [],
});
(async () => {
  const errs = m.validate ? m.validate() : null;
  if (errs) { console.error('Geçersiz:', errs); process.exit(1); }
  await new TwaGenerator().createTwaProject(target, m, new ConsoleLog('olustur'));
  await m.saveToFile(path.join(target, 'twa-manifest.json'));
  console.log('PROJE_OK', target);
})().catch(e => { console.error(e); process.exit(1); });
