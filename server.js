
require('dotenv').config();

const express = require('express');
const cors = require('cors');

const { testConnection } = require('./src/config/database');

const app = express();

const PORT = process.env.PORT || 3000;

const allowedOrigins = [
    process.env.CLIENT_URL,
    process.env.ADMIN_URL
].filter(Boolean);


// Configurações do servidor

app.use(cors({
    origin: function (origin, callback) {
        if (!origin || allowedOrigins.includes(origin)) {
            callback(null, true);
        } else {
            callback(new Error('Origem não autorizada.'));
        }
    }
}));

app.use(express.json());


// Rota para verificar a API

app.get('/api/health', (req, res) => {
    res.status(200).json({
        status: 'online',
        message: 'API Mayane Braid Cachos funcionando.'
    });
});


// Rota para verificar o banco de dados

app.get('/api/health/database', async (req, res) => {
    try {
        const database = await testConnection();

        res.status(200).json({
            status: 'connected',
            time: database.now
        });

    } catch (error) {
        res.status(503).json({
            status: 'disconnected',
            message: 'Banco de dados indisponível.'
        });
    }
});


// Iniciar servidor

app.listen(PORT, () => {
    console.log(`API rodando em http://localhost:${PORT}`);
});
