// Vercel Serverless Function: GET /api/version
// Reports the latest Finora version and where to download the Android APK.
// Override the defaults with Vercel Environment Variables:
//   APP_VERSION (e.g. 1.2.0), APP_BUILD (e.g. 3),
//   APK_URL (e.g. /download/finora-1.2.0.apk), APP_NOTES.

const DEFAULT_VERSION = '1.2.0';
const DEFAULT_BUILD = 3;
const DEFAULT_APK_URL = '/download/finora-1.2.0.apk';
const DEFAULT_NOTES =
  'Widget dinamis dengan grafik dan tombol catat cepat, unggah foto, ' +
  'kurs terbaru, login baru, dan pemilih tanggal laporan.';

module.exports = async function handler(req, res) {
  if (req.method && req.method !== 'GET') {
    res.setHeader('Allow', 'GET');
    res.status(405).json({ error: 'Method not allowed' });
    return;
  }

  const version = (process.env.APP_VERSION || DEFAULT_VERSION).trim();
  const build = Number.parseInt(process.env.APP_BUILD || DEFAULT_BUILD, 10);
  const apkUrl = (process.env.APK_URL || DEFAULT_APK_URL).trim();
  const notes = (process.env.APP_NOTES || DEFAULT_NOTES).trim();

  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.status(200).json({
    name: 'Finora',
    version,
    build: Number.isFinite(build) ? build : DEFAULT_BUILD,
    notes,
    apk_url: apkUrl,
    web_url: '/',
  });
};
