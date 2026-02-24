#!/bin/bash

# Ordner erstellen
mkdir -p mein-shop/api
cd mein-shop

# vercel.json
cat > vercel.json << 'EOF'
{
  "rewrites": [
    { "source": "/(.*)", "destination": "/index.html" }
  ]
}
EOF

# .env
cat > .env << 'EOF'
TELEGRAM_BOT_TOKEN=dein_telegram_bot_token
TELEGRAM_CHAT_ID=deine_chat_id
ADMIN_PASSWORT=DeinSicheresPasswort123
ADMIN_TOKEN=AdminToken123456789ABCDEF
EOF

# api/produkte.js
cat > api/produkte.js << 'ENDOFFILE'
let produkte = [
    { id: 1, name: 'Produkt A', preis: 19.99 },
    { id: 2, name: 'Produkt B', preis: 29.99 }
];

const ADMIN_TOKEN = process.env.ADMIN_TOKEN;

function isValidAdmin(req) {
    const token = req.headers.authorization?.replace('Bearer ', '');
    return token === ADMIN_TOKEN;
}

export default async function handler(req, res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, DELETE, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');

    if (req.method === 'OPTIONS') return res.status(200).end();

    if (req.method === 'GET') {
        return res.json({ produkte });
    }

    if (req.method === 'POST') {
        if (!isValidAdmin(req)) return res.status(401).json({ error: 'Nicht autorisiert' });
        const { name, preis } = req.body;
        if (!name || !preis) return res.status(400).json({ error: 'Name und Preis erforderlich' });
        
        const neuesProdukt = { id: Date.now(), name, preis: parseFloat(preis) };
        produkte.push(neuesProdukt);
        return res.json({ success: true, produkt: neuesProdukt });
    }

    if (req.method === 'DELETE') {
        if (!isValidAdmin(req)) return res.status(401).json({ error: 'Nicht autorisiert' });
        const { id } = req.body;
        produkte = produkte.filter(p => p.id !== id);
        return res.json({ success: true });
    }

    return res.status(405).json({ error: 'Methode nicht erlaubt' });
}
ENDOFFILE

# api/bestellen.js
cat > api/bestellen.js << 'ENDOFFILE'
const fetch = (...args) => import('node-fetch').then(({ default: fetch }) => fetch(...args));

export default async function handler(req, res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

    if (req.method === 'OPTIONS') return res.status(200).end();
    if (req.method !== 'POST') return res.status(405).json({ error: 'Nur POST erlaubt' });

    try {
        const { name, telefon, adresse, produkte, gesamtpreis } = req.body;

        if (!name || !telefon || !adresse || !produkte?.length) {
            return res.status(400).json({ error: 'Bitte alle Felder ausfüllen' });
        }

        const produktListe = produkte
            .map(p => "• " + p.name + " x" + p.anzahl + " = " + (p.preis * p.anzahl).toFixed(2) + "€")
            .join('\n');

        const nachricht = `
🛒 *Neue Bestellung*

*Name:* ${name}
*Telefon:* ${telefon}
*Adresse:* ${adresse}

*Produkte:*
${produktListe}

💰 *Gesamtpreis:* ${gesamtpreis}`;

        const telegramResponse = await fetch(
            "https://api.telegram.org/bot" + process.env.TELEGRAM_BOT_TOKEN + "/sendMessage",
            {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                    chat_id: process.env.TELEGRAM_CHAT_ID,
                    text: nachricht,
                    parse_mode: 'Markdown'
                })
            }
        );

        const telegramData = await telegramResponse.json();
        if (!telegramData.ok) return res.status(500).json({ error: 'Telegram Fehler' });

        res.json({ success: true, message: 'Bestellung gesendet!' });
    } catch (error) {
        console.error('Server Error:', error);
        res.status(500).json({ error: 'Server Fehler' });
    }
}
ENDOFFILE

# api/admin-auth.js
cat > api/admin-auth.js << 'ENDOFFILE'
export default async function handler(req, res) {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

    if (req.method === 'OPTIONS') return res.status(200).end();
    if (req.method !== 'POST') return res.status(405).json({ error: 'Nur POST erlaubt' });

    const { passwort } = req.body;

    if (passwort === process.env.ADMIN_PASSWORT) {
        res.json({ success: true, token: process.env.ADMIN_TOKEN });
    } else {
        res.status(401).json({ error: 'Falsches Passwort' });
    }
}
ENDOFFILE

# index.html
cat > index.html << 'ENDOFFILE'
<!DOCTYPE html>
<html lang="de">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Mein Shop</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-gray-100 min-h-screen">
    <div class="max-w-3xl mx-auto p-4">
        <div class="flex justify-between items-center mb-6">
            <h1 class="text-3xl font-bold text-gray-800">🛒 Mein Shop</h1>
            <a href="admin.html" class="text-gray-500 text-sm hover:text-gray-700">Admin</a>
        </div>

        <div id="produkte-liste" class="grid gap-4 mb-8">
            <div class="text-center text-gray-500 py-8">Laden...</div>
        </div>

        <div id="warenkorb-summary" class="hidden bg-white p-4 rounded-lg shadow mb-8">
            <div class="flex justify-between items-center text-xl font-bold">
                <span>Warenkorb: <span id="artikelanzahl">0</span> Artikel</span>
                <span id="gesamtpreis">0.00€</span>
            </div>
        </div>

        <form id="bestellformular" class="bg-white p-6 rounded-lg shadow hidden">
            <h2 class="text-xl font-bold mb-4">Ihre Daten</h2>
            
            <div class="mb-4">
                <label class="block mb-1 font-medium">Name *</label>
                <input type="text" name="name" required class="w-full p-2 border rounded focus:ring-2 focus:ring-blue-500">
            </div>

            <div class="mb-4">
                <label class="block mb-1 font-medium">Telefon *</label>
                <input type="tel" name="telefon" required class="w-full p-2 border rounded focus:ring-2 focus:ring-blue-500">
            </div>

            <div class="mb-4">
                <label class="block mb-1 font-medium">Lieferadresse *</label>
                <textarea name="adresse" required rows="3" class="w-full p-2 border rounded focus:ring-2 focus:ring-blue-500"></textarea>
            </div>

            <button type="submit" class="w-full bg-blue-600 text-white py-3 rounded-lg font-bold hover:bg-blue-700">
                Jetzt bestellen
            </button>
        </form>

        <div id="nachricht" class="hidden mt-4 p-4 rounded-lg text-center text-white"></div>
    </div>

    <script>
        let produkte = [];
        let warenkorb = {};

        document.addEventListener('DOMContentLoaded', () => produkteLaden());

        async function produkteLaden() {
            try {
                const response = await fetch('/api/produkte');
                const daten = await response.json();
                produkte = daten.produkte;
                produkteAnzeigen();
            } catch (error) {
                console.error('Fehler:', error);
            }
        }

        function produkteAnzeigen() {
            const container = document.getElementById('produkte-liste');
            if (produkte.length === 0) {
                container.innerHTML = '<div class="text-center text-gray-500 py-8">Keine Produkte verfügbar</div>';
                return;
            }
            container.innerHTML = produkte.map(p => `
                <div class="bg-white p-4 rounded-lg shadow flex justify-between items-center">
                    <div>
                        <h3 class="font-bold text-lg">${p.name}</h3>
                        <p class="text-2xl font-bold text-blue-600">${p.preis.toFixed(2)}€</p>
                    </div>
                    <div class="flex items-center gap-3">
                        <button onclick="mengeAendern(${p.id}, -1)" class="bg-gray-200 w-10 h-10 rounded-full font-bold text-xl">−</button>
                        <span id="menge-${p.id}" class="w-12 text-center text-xl font-bold">0</span>
                        <button onclick="mengeAendern(${p.id}, 1)" class="bg-gray-200 w-10 h-10 rounded-full font-bold text-xl">+</button>
                    </div>
                </div>
            `).join('');
        }

        function mengeAendern(produktId, aenderung) {
            const produkt = produkte.find(p => p.id === produktId);
            if (!produkt) return;
            if (!warenkorb[produktId]) warenkorb[produktId] = 0;
            warenkorb[produktId] = Math.max(0, warenkorb[produktId] + aenderung);
            document.getElementById('menge-' + produktId).textContent = warenkorb[produktId];
            warenkorbAktualisieren();
        }

        function warenkorbAktualisieren() {
            let anzahl = 0, preis = 0;
            for (const [id, menge] of Object.entries(warenkorb)) {
                if (menge > 0) {
                    const produkt = produkte.find(p => p.id === parseInt(id));
                    if (produkt) { anzahl += menge; preis += produkt.preis * menge; }
                }
            }
            document.getElementById('artikelanzahl').textContent = anzahl;
            document.getElementById('gesamtpreis').textContent + preis.toFixed(2) + '€';
            
            const summary = document.getElementById('warenkorb-summary');
            const form = document.getElementById('bestellformular');
            if (anzahl > 0) { summary.classList.remove('hidden'); form.classList.remove('hidden'); }
            else { summary.classList.add('hidden'); form.classList.add('hidden'); }
        }

        document.getElementById('bestellformular').addEventListener('submit', async (e) => {
            e.preventDefault();
            const bestellteProdukte = [];
            for (const [id, menge] of Object.entries(warenkorb)) {
                if (menge > 0) {
                    const produkt = produkte.find(p => p.id === parseInt(id));
                    if (produkt) bestellteProdukte.push({ name: produkt.name, preis: produkt.preis, anzahl: menge });
                }
            }
            if (bestellteProdukte.length === 0) { nachrichtAnzeigen('Warenkorb ist leer!', 'red'); return; }

            const formData = new FormData(e.target);
            const daten = {
                name: formData.get('name'),
                telefon: formData.get('telefon'),
                adresse: formData.get('adresse'),
                produkte: bestellteProdukte,
                gesamtpreis: document.getElementById('gesamtpreis').textContent
            };

            const button = e.target.querySelector('button');
            button.disabled = true; button.textContent = 'Wird gesendet...';

            try {
                const response = await fetch('/api/bestellen', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify(daten)
                });
                const ergebnis = await response.json();
                if (ergebnis.success) {
                    nachrichtAnzeigen('✅ Bestellung erfolgreich!', 'green');
                    e.target.reset(); warenkorb = {};
                    produkte.forEach(p => document.getElementById('menge-' + p.id).textContent = '0');
                    warenkorbAktualisieren();
                } else { nachrichtAnzeigen('❌ ' + (ergebnis.error || 'Fehler'), 'red'); }
            } catch (error) { nachrichtAnzeigen('❌ Netzwerkfehler', 'red'); }
            button.disabled = false; button.textContent = 'Jetzt bestellen';
        });

        function nachrichtAnzeigen(text, farbe) {
            const nachricht = document.getElementById('nachricht');
            nachricht.textContent = text;
            nachricht.className = 'mt-4 p-4 rounded-lg text-center text-white bg-' + farbe + '-500';
            nachricht.classList.remove('hidden');
            setTimeout(() => nachricht.classList.add('hidden'), 5000);
        }
    </script>
</body>
</html>
ENDOFFILE

# admin.html
cat > admin.html << 'ENDOFFILE'
<!DOCTYPE html>
<html lang="de">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Admin - Mein Shop</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-gray-100 min-h-screen">
    <div id="login-modal" class="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50">
        <div class="bg-white p-8 rounded-lg shadow-xl w-full max-w-md">
            <h2 class="text-2xl font-bold mb-6 text-center">🔐 Admin Login</h2>
            <form id="login-form">
                <div class="mb-4">
                    <label class="block mb-1 font-medium">Passwort</label>
                    <input type="password" id="admin-passwort" required class="w-full p-3 border rounded-lg">
                </div>
                <button type="submit" class="w-full bg-blue-600 text-white py-3 rounded-lg font-bold hover:bg-blue-700">
                    Anmelden
                </button>
            </form>
            <p id="login-fehler" class="hidden mt-4 text-red-500 text-center"></p>
        </div>
    </div>

    <div id="admin-dashboard" class="hidden max-w-4xl mx-auto p-4">
        <div class="flex justify-between items-center mb-6">
            <h1 class="text-3xl font-bold">⚙️ Admin-Bereich</h1>
            <button onclick="logout()" class="text-red-500 hover:text-red-700">Logout</button>
        </div>

        <div class="bg-white p-6 rounded-lg shadow mb-6">
            <h2 class="text-xl font-bold mb-4">➕ Neues Produkt</h2>
            <form id="produkt-form" class="flex gap-4 flex-wrap">
                <input type="text" id="produkt-name" placeholder="Produktname" required class="flex-1 p-3 border rounded-lg min-w-[200px]">
                <input type="number" id="produkt-preis" placeholder="Preis (€)" step="0.01" required class="w-32 p-3 border rounded-lg">
                <button type="submit" class="bg-green-600 text-white px-6 py-3 rounded-lg font-bold hover:bg-green-700">
                    Hinzufügen
                </button>
            </form>
            <p id="produkt-nachricht" class="hidden mt-4"></p>
        </div>

        <div class="bg-white p-6 rounded-lg shadow">
            <h2 class="text-xl font-bold mb-4">📦 Produkte verwalten</h2>
            <div id="admin-produkte" class="space-y-3"><p class="text-gray-500">Laden...</p></div>
        </div>
    </div>

    <script>
        let adminToken = localStorage.getItem('adminToken');
        
        if (adminToken) {
            document.getElementById('login-modal').classList.add('hidden');
            document.getElementById('admin-dashboard').classList.remove('hidden');
            produkteLaden();
        }

        document.getElementById('login-form').addEventListener('submit', async (e) => {
            e.preventDefault();
            const passwort = document.getElementById('admin-passwort').value;
            const fehler = document.getElementById('login-fehler');

            try {
                const response = await fetch('/api/admin-auth', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ passwort })
                });
                const daten = await response.json();
                if (daten.success) {
                    adminToken = daten.token;
                    localStorage.setItem('adminToken', adminToken);
                    document.getElementById('login-modal').classList.add('hidden');
                    document.getElementById('admin-dashboard').classList.remove('hidden');
                    produkteLaden();
                } else {
                    fehler.textContent = daten.error || 'Fehler';
                    fehler.classList.remove('hidden');
                }
            } catch (error) {
                fehler.textContent = 'Verbindungsfehler';
                fehler.classList.remove('hidden');
            }
        });

        function logout() { localStorage.removeItem('adminToken'); location.reload(); }

        async function produkteLaden() {
            try {
                const response = await fetch('/api/produkte');
                const daten = await response.json();
                produkteAnzeigen(daten.produkte);
            } catch (error) { console.error('Fehler:', error); }
        }

        function produkteAnzeigen(produkte) {
            const container = document.getElementById('admin-produkte');
            if (!produkte?.length) { container.innerHTML = '<p class="text-gray-500">Keine Produkte</p>'; return; }
            container.innerHTML = produkte.map(p => '
                <div class="flex justify-between items-center p-4 bg-gray-50 rounded-lg">
                    <div><span class="font-bold text-lg">' + p.name + '</span>
                    <span class="text-blue-600 font-bold ml-3">' + p.preis.toFixed(2) + '€</span></div>
                    <button onclick="produktLoeschen(' + p.id + ')" class="bg-red-500 text-white px-4 py-2 rounded hover:bg-red-600">Löschen</button>
                </div>
            ').join('');
        }

        document.getElementById('produkt-form').addEventListener('submit', async (e) => {
            e.preventDefault();
            const name = document.getElementById('produkt-name').value;
            const preis = document.getElementById('produkt-preis').value;
            const nachricht = document.getElementById('produkt-nachricht');

            try {
                const response = await fetch('/api/produkte', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json', 'Authorization': 'Bearer ' + adminToken },
                    body: JSON.stringify({ name, preis: parseFloat(preis) })
                });
                const daten = await response.json();
                if (daten.success) {
                    nachricht.textContent = '✅ Produkt hinzugefügt!';
                    nachricht.className = 'mt-4 text-green-600';
                    document.getElementById('produkt-form').reset();
                    produkteLaden();
                } else {
                    nachricht.textContent = '❌ ' + (daten.error || 'Fehler');
                    nachricht.className = 'mt-4 text-red-600';
                }
            } catch (error) { nachricht.textContent = '❌ Fehler'; nachricht.className = 'mt-4 text-red-600'; }
            setTimeout(() => nachricht.classList.add('hidden'), 3000);
        });

        async function produktLoeschen(id) {
            if (!confirm('Produkt wirklich löschen?')) return;
            try {
                const response = await fetch('/api/produkte', {
                    method: 'DELETE',
                    headers: { 'Content-Type': 'application/json', 'Authorization': 'Bearer ' + adminToken },
                    body: JSON.stringify({ id })
                });
                const daten = await response.json();
                if (daten.success) produkteLaden();
                else alert(daten.error || 'Fehler');
            } catch (error) { alert('Fehler beim Löschen'); }
        }
    </script>
</body>
</html>
ENDOFFILE

# ZIP erstellen
zip -r mein-shop.zip .
cd ..
echo "✅ Fertig! ZIP erstellt: mein-shop.zip"

echo ""
echo "Struktur:"
ls -la mein-shop/
