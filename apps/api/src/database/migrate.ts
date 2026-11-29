import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import { fileURLToPath } from 'url';
import { pool, query } from './connection.js';
import { logger } from '../logging/logger.js';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

export async function runMigrations(retries = 5): Promise<void> {
  logger.info('Starting database migrations...');
  const candidatePaths = [
    path.join(__dirname, 'schema.sql'),
    path.resolve(__dirname, '../../src/database/schema.sql'),
    path.resolve(process.cwd(), 'apps/api/src/database/schema.sql'),
    path.resolve(process.cwd(), 'src/database/schema.sql'),
  ];
  const schemaPath = candidatePaths.find((p) => fs.existsSync(p));
  if (!schemaPath) {
    throw new Error(`Migration failed: schema.sql not found in candidate paths: ${candidatePaths.join(', ')}`);
  }
  const sql = fs.readFileSync(schemaPath, 'utf8');
  const checksum = crypto.createHash('sha256').update(sql).digest('hex');

  let client;
  for (let attempt = 1; attempt <= retries; attempt++) {
    try {
      client = await pool.connect();
      break;
    } catch (err) {
      if (attempt === retries) throw err;
      logger.warn({ attempt, err }, 'Failed to connect to database for migration, retrying in 2s...');
      await new Promise((resolve) => setTimeout(resolve, 2000));
    }
  }

  if (!client) {
    throw new Error('Database connection failed after multiple retries');
  }

  try {
    await client.query('BEGIN');
    // Ensure migrations ledger table exists
    await client.query(`
      CREATE TABLE IF NOT EXISTS schema_migrations (
        version VARCHAR(128) PRIMARY KEY,
        checksum VARCHAR(64) NOT NULL,
        applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
    `);

    // Apply idempotent schema definition
    await client.query(sql);

    // Record migration in ledger
    await client.query(`
      INSERT INTO schema_migrations (version, checksum, applied_at)
      VALUES ($1, $2, NOW())
      ON CONFLICT (version) DO UPDATE SET
        checksum = EXCLUDED.checksum,
        applied_at = NOW();
    `, ['001_core_schema', checksum]);

    await client.query('COMMIT');
    logger.info({ version: '001_core_schema', checksum }, 'Database migrations applied and recorded successfully');
  } catch (error) {
    await client.query('ROLLBACK');
    logger.error({ err: error }, 'Failed to apply database migrations');
    throw error;
  } finally {
    client.release();
  }
}

// Execute directly if run as CLI script
const isMainScript = process.argv[1] && (
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url) ||
  process.argv[1].endsWith('migrate.ts') ||
  process.argv[1].endsWith('migrate.js')
);

if (isMainScript) {
  runMigrations()
    .then(async () => {
      logger.info('Migration complete');
      await pool.end();
      process.exit(0);
    })
    .catch(async (err) => {
      console.error('Migration failed:', err);
      logger.error({ err }, 'Migration script error');
      await pool.end();
      process.exit(1);
    });
}
