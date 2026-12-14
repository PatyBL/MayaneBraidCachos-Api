
const { Pool } = require('pg');

const pool = new Pool({
    host: process.env.DB_HOST,
    port: Number(process.env.DB_PORT),
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME,

    ssl: process.env.DB_SSL === 'true'
        ? { rejectUnauthorized: false }
        : false
});

pool.on('error', (error) => {
    console.error('Erro inesperado na conexão com o banco:', error);
});

async function testConnection() {
    const result = await pool.query('SELECT NOW()');

    return result.rows[0];
}

module.exports = {
    pool,
    testConnection
};
