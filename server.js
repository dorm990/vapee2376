require('dotenv').config();
const express = require('express');
const { Pool } = require('pg');
const TelegramBot = require('node-telegram-bot-api');
const path = require('path');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());
app.use(express.static('public'));

const pool = new Pool({
    connectionString: process.env.DATABASE_URL,
    ssl: process.env.NODE_ENV === 'production' ? { rejectUnauthorized: false } : false
});

pool.connect((err, client, release) => {
    if (err) {
        console.error('❌ БД:', err.message);
    } else {
        console.log('✅ База подключена');
        release();
    }
});

// TELEGRAM BOT - POLLING MODE (надёжнее!)
const bot = new TelegramBot(process.env.TELEGRAM_BOT_TOKEN, { 
    polling: {
        interval: 300,
        autoStart: true,
        params: {
            timeout: 10
        }
    }
});

console.log('🤖 Бот запущен в режиме polling');

bot.on('polling_error', (error) => {
    console.log('Polling error:', error.code);
});

// BOT COMMANDS
bot.onText(/\/start/, async (msg) => {
    const chatId = msg.chat.id;
    const userId = msg.from.id;
    const username = msg.from.username || '';
    const firstName = msg.from.first_name || '';
    const lastName = msg.from.last_name || '';

    console.log('📱 /start от пользователя:', userId, firstName);

    try {
        await pool.query(`
            INSERT INTO users (telegram_id, username, first_name, last_name, points, role)
            VALUES ($1, $2, $3, $4, 0, 'client')
            ON CONFLICT (telegram_id) DO UPDATE 
            SET username = $2, first_name = $3, last_name = $4, last_login = NOW()
        `, [userId, username, firstName, lastName]);

        const webAppUrl = process.env.WEB_APP_URL || `https://${process.env.RENDER_EXTERNAL_HOSTNAME}` || 'http://localhost:3000';

        await bot.sendMessage(chatId, 
            `🎉 *Добро пожаловать в Vape Loyalty!*\n\n` +
            `💰 Зарабатывайте баллы за покупки\n` +
            `🎁 Обменивайте на подарки\n` +
            `♻️ Сдавайте устройства на утилизацию\n\n` +
            `Откройте приложение чтобы начать!`,
            {
                parse_mode: 'Markdown',
                reply_markup: {
                    inline_keyboard: [
                        [{ text: '🚀 Открыть приложение', web_app: { url: webAppUrl } }],
                        [{ text: '💰 Мой баланс', callback_data: 'balance' }],
                        [{ text: '🎁 Награды', callback_data: 'rewards' }]
                    ]
                }
            }
        );

        console.log('✅ Сообщение отправлено пользователю:', userId);
    } catch (error) {
        console.error('❌ Ошибка /start:', error.message);
        bot.sendMessage(chatId, '❌ Произошла ошибка. Попробуйте ещё раз.');
    }
});

bot.on('callback_query', async (query) => {
    const chatId = query.message.chat.id;
    const userId = query.from.id;

    try {
        if (query.data === 'balance') {
            const result = await pool.query('SELECT points FROM users WHERE telegram_id = $1', [userId]);
            const points = result.rows[0]?.points || 0;
            bot.answerCallbackQuery(query.id, { text: `💰 Ваш баланс: ${points} баллов`, show_alert: true });
        } else if (query.data === 'rewards') {
            const result = await pool.query('SELECT * FROM rewards WHERE is_active = true ORDER BY points_cost LIMIT 5');
            let message = '🎁 *Топ-5 наград:*\n\n';
            result.rows.forEach(reward => {
                message += `• ${reward.title} — ${reward.points_cost} баллов\n`;
            });
            message += '\n📱 Откройте приложение для полного каталога';
            bot.sendMessage(chatId, message, { parse_mode: 'Markdown' });
        }
    } catch (error) {
        bot.answerCallbackQuery(query.id, { text: '❌ Ошибка' });
    }
});

// API
app.get('/health', async (req, res) => {
    try {
        await pool.query('SELECT 1');
        res.json({ status: 'ok', database: true, bot: 'polling' });
    } catch (error) {
        res.json({ status: 'error', database: false });
    }
});

app.get('/api/user/:telegramId', async (req, res) => {
    try {
        const result = await pool.query('SELECT * FROM users WHERE telegram_id = $1', [req.params.telegramId]);
        if (result.rows.length === 0) {
            return res.status(404).json({ error: 'User not found' });
        }
        res.json(result.rows[0]);
    } catch (error) {
        res.status(500).json({ error: 'Server error' });
    }
});

app.get('/api/rewards', async (req, res) => {
    try {
        const result = await pool.query('SELECT * FROM rewards WHERE is_active = true ORDER BY points_cost');
        res.json(result.rows);
    } catch (error) {
        res.status(500).json({ error: 'Server error' });
    }
});

app.get('/api/transactions/:telegramId', async (req, res) => {
    try {
        const result = await pool.query(`
            SELECT t.*, s.name as store_name
            FROM transactions t
            LEFT JOIN stores s ON t.store_id = s.id
            JOIN users u ON t.user_id = u.id
            WHERE u.telegram_id = $1
            ORDER BY t.created_at DESC
            LIMIT 50
        `, [req.params.telegramId]);
        res.json(result.rows);
    } catch (error) {
        res.status(500).json({ error: 'Server error' });
    }
});

app.get('/api/stores', async (req, res) => {
    try {
        const result = await pool.query('SELECT * FROM stores WHERE is_active = true ORDER BY name');
        res.json(result.rows);
    } catch (error) {
        res.status(500).json({ error: 'Server error' });
    }
});

app.get('/', (req, res) => {
    res.sendFile(path.join(__dirname, 'public', 'index.html'));
});

app.get('/cashier', (req, res) => {
    res.sendFile(path.join(__dirname, 'public', 'cashier', 'index.html'));
});

app.get('/admin', (req, res) => {
    res.sendFile(path.join(__dirname, 'public', 'admin', 'index.html'));
});

app.listen(PORT, () => {
    console.log(`🚀 Сервер запущен на порту ${PORT}`);
    console.log(`📱 Mini App: http://localhost:${PORT}`);
    console.log(`💼 Кассир: http://localhost:${PORT}/cashier`);
    console.log(`👨‍💼 Админ: http://localhost:${PORT}/admin`);
});
