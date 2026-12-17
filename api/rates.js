// Vercel Serverless Function: GET /api/rates
// Returns the latest exchange rates (base USD) for the currencies the app
// supports. Source: https://open.er-api.com (free, no API key).

const SUPPORTED = ['IDR', 'USD', 'EUR', 'SGD', 'MYR', 'JPY', 'GBP', 'AUD'];
const SOURCE_URL = 'https://open.er-api.com/v6/latest/USD';

module.exports = async function handler(req, res) {
  if (req.method && req.method !== 'GET') {
    res.setHeader('Allow', 'GET');
    res.status(405).json({ error: 'Method not allowed' });
    return;
  }

  try {
    const response = await fetch(SOURCE_URL, {
      headers: { Accept: 'application/json' },
    });
    if (!response.ok) {
      throw new Error(`Source returned ${response.status}`);
    }
    const data = await response.json();
    const sourceRates = data && data.rates;
    if (!sourceRates || typeof sourceRates !== 'object') {
      throw new Error('Invalid source payload');
    }

    const rates = {};
    for (const code of SUPPORTED) {
      const value = sourceRates[code];
      if (typeof value === 'number' && value > 0) rates[code] = value;
    }

    const updatedAt =
      typeof data.time_last_update_unix === 'number'
        ? new Date(data.time_last_update_unix * 1000).toISOString()
        : new Date().toISOString();

    res.setHeader('Cache-Control', 'public, s-maxage=3600, stale-while-revalidate=86400');
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.status(200).json({ base: 'USD', updated_at: updatedAt, rates });
  } catch (error) {
    res.setHeader('Cache-Control', 'no-store');
    res.status(502).json({ error: 'Failed to fetch exchange rates' });
  }
};
