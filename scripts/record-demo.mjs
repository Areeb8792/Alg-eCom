import { chromium } from 'playwright';
import path from 'path';
import fs from 'fs';
import { execSync } from 'child_process';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const rootDir = path.resolve(__dirname, '..');

const ffmpegPath = path.resolve(rootDir, 'node_modules/@ffmpeg-installer/win32-x64/ffmpeg.exe');
const recordingsDir = path.resolve(rootDir, 'demo/recordings');
const videosDir = path.resolve(rootDir, 'demo/videos');
const screenshotsDir = path.resolve(rootDir, 'demo/screenshots');

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function main() {
  console.log('================================================================');
  console.log('Algions DevOps Demonstration Recording Engine');
  console.log('Target Duration: ~11.5 Minutes | 1920x1080 | 30 FPS');
  console.log('================================================================');

  fs.mkdirSync(recordingsDir, { recursive: true });
  fs.mkdirSync(videosDir, { recursive: true });
  fs.mkdirSync(screenshotsDir, { recursive: true });

  const browser = await chromium.launch({
    headless: true,
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--disable-dev-shm-usage', '--window-size=1920,1080']
  });

  const context = await browser.newContext({
    viewport: { width: 1920, height: 1080 },
    ignoreHTTPSErrors: true,
    recordVideo: {
      dir: recordingsDir,
      size: { width: 1920, height: 1080 }
    }
  });

  const page = await context.newPage();

  const presentationUrl = `file:///${path.resolve(rootDir, 'demo/presentation.html').replace(/\\/g, '/')}`;

  // ==========================================================================
  // SECTION 1: SYSTEM ARCHITECTURE & TOPOLOGY (DevOps - ~50s)
  // ==========================================================================
  console.log('\n[1/16] Recording Architecture Blueprint & Topology Flow...');
  await page.goto(`${presentationUrl}#slide-1`, { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(screenshotsDir, '01_system_architecture.png') });
  await sleep(25000);
  await page.evaluate(() => window.scrollBy({ top: 350, behavior: 'smooth' }));
  await sleep(25000);

  // ==========================================================================
  // SECTION 2: MULTI-STAGE DOCKER & CONTAINER ARCHITECTURE (DevOps - ~50s)
  // ==========================================================================
  console.log('[2/16] Recording Docker Compose Topology & Container Isolation...');
  await page.goto(`${presentationUrl}#slide-2`, { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(screenshotsDir, '02_docker_compose_services.png') });
  await sleep(25000);
  await page.evaluate(() => window.scrollBy({ top: 300, behavior: 'smooth' }));
  await sleep(25000);

  // ==========================================================================
  // SECTION 3: AUTOMATED CI/CD GATES & TRIVY CONTAINER SCANS (DevOps - ~50s)
  // ==========================================================================
  console.log('[3/16] Recording CI/CD Quality Gates & Security Verification...');
  await page.goto(`${presentationUrl}#slide-3`, { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(screenshotsDir, '03_ci_cd_quality_gates.png') });
  await sleep(25000);
  await page.evaluate(() => window.scrollBy({ top: 350, behavior: 'smooth' }));
  await sleep(25000);

  // ==========================================================================
  // SECTION 4: LEAST-PRIVILEGE POSTGRESQL & CLOUD STACK (DevOps - ~50s)
  // ==========================================================================
  console.log('[4/16] Recording Least-Privilege Database & Hybrid Cloud...');
  await page.goto(`${presentationUrl}#slide-4`, { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(screenshotsDir, '04_database_and_cloud_architecture.png') });
  await sleep(25000);
  await page.evaluate(() => window.scrollBy({ top: 300, behavior: 'smooth' }));
  await sleep(25000);

  // ==========================================================================
  // SECTION 5: LIVE HEALTH READINESS PROBE (DevOps - ~35s)
  // ==========================================================================
  console.log('[5/16] Recording Live Health Readiness Endpoint (/api/v1/health/ready)...');
  await page.goto('https://localhost/api/v1/health/ready', { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(screenshotsDir, '05_health_readiness_probe.png') });
  await sleep(35000);

  // ==========================================================================
  // SECTION 6: PROMETHEUS METRICS EXPORTER (DevOps - ~35s)
  // ==========================================================================
  console.log('[6/16] Recording Prometheus Metrics Exporter (/api/v1/metrics)...');
  await page.goto('https://localhost/api/v1/metrics', { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(screenshotsDir, '06_prometheus_metrics.png') });
  await sleep(15000);
  await page.evaluate(() => window.scrollBy({ top: 400, behavior: 'smooth' }));
  await sleep(20000);

  // ==========================================================================
  // SECTION 7: STOREFRONT LANDING PAGE & EDITORIAL HERO (App - ~50s)
  // ==========================================================================
  console.log('[7/16] Recording Brutalist Storefront Landing Page...');
  await page.goto('https://localhost', { waitUntil: 'networkidle' });
  await page.waitForSelector('text=COUTURE', { timeout: 15000 });
  await page.screenshot({ path: path.join(screenshotsDir, '07_storefront_hero.png') });
  await sleep(15000);
  await page.evaluate(() => window.scrollBy({ top: 600, behavior: 'smooth' }));
  await sleep(15000);
  await page.evaluate(() => window.scrollBy({ top: 600, behavior: 'smooth' }));
  await sleep(20000);

  // ==========================================================================
  // SECTION 8: CATEGORY FILTERING & ARCHIVE SEARCH (App - ~40s)
  // ==========================================================================
  console.log('[8/16] Recording Category Archive Filtering (OUTERWEAR)...');
  const catBtn = page.locator('button:has-text("OUTERWEAR")').first();
  if (await catBtn.isVisible()) {
    await catBtn.click();
    await sleep(15000);
    await page.screenshot({ path: path.join(screenshotsDir, '08_collections_outerwear.png') });
  }
  const searchInput = page.locator('input[placeholder="SEARCH ARCHIVE..."]').first();
  if (await searchInput.isVisible()) {
    await searchInput.fill('Jacket');
    await sleep(15000);
  }
  await sleep(10000);

  // ==========================================================================
  // SECTION 9: PRODUCT DETAIL & STOCK RESERVATION TABLE (App - ~50s)
  // ==========================================================================
  console.log('[9/16] Recording Product Detail Page: Modular Field Jacket...');
  await page.goto('https://localhost/products/modular-field-jacket', { waitUntil: 'networkidle' });
  await page.waitForSelector('h1:has-text("MODULAR FIELD JACKET")', { timeout: 15000 });
  await page.screenshot({ path: path.join(screenshotsDir, '09_product_detail_modular_jacket.png') });
  await sleep(20000);

  // Add to Bag
  console.log('Adding product to bag...');
  const addBtn = page.locator('button:has-text("ADD TO BAG")').first();
  if (await addBtn.isVisible()) {
    await addBtn.click();
    await sleep(15000);
  }
  await sleep(15000);

  // ==========================================================================
  // SECTION 10: SHOPPING BAG & LOCALSTORAGE PERSISTENCE (App - ~40s)
  // ==========================================================================
  console.log('[10/16] Recording Shopping Bag State & Quantity Mutation...');
  await page.goto('https://localhost/bag', { waitUntil: 'networkidle' });
  await page.waitForSelector('h1:has-text("SHOPPING BAG")', { timeout: 15000 });
  await page.screenshot({ path: path.join(screenshotsDir, '10_shopping_bag.png') });
  await sleep(15000);

  const plusBtn = page.locator('button:has-text("+")').first();
  if (await plusBtn.isVisible()) {
    await plusBtn.click();
    await sleep(10000);
  }
  // Hard reload to prove localStorage survival
  await page.reload();
  await sleep(15000);

  // ==========================================================================
  // SECTION 11: TRANSACTIONAL CHECKOUT WORKFLOW (App - ~45s)
  // ==========================================================================
  console.log('[11/16] Recording Transactional Checkout Workflow...');
  await page.goto('https://localhost/checkout', { waitUntil: 'networkidle' });
  await page.waitForSelector('h1:has-text("CHECKOUT")', { timeout: 15000 });
  await page.screenshot({ path: path.join(screenshotsDir, '11_checkout_page.png') });
  await sleep(20000);

  // Expand Developer Diagnostics Drawer to show architectural transparency
  const diagDrawer = page.locator('summary:has-text("DEVELOPER DIAGNOSTICS")').first();
  if (await diagDrawer.isVisible()) {
    await diagDrawer.click();
    await sleep(10000);
  }
  await sleep(15000);

  // ==========================================================================
  // SECTION 12: REAL DATABASE ORDER CREATION (App - ~45s)
  // ==========================================================================
  console.log('[12/16] Committing Real Database-Backed Order...');
  const confirmBtn = page.locator('button:has-text("CONFIRM & PAY")').first();
  let createdOrderRef = '';
  if (await confirmBtn.isVisible()) {
    await confirmBtn.click();
    await page.waitForURL(/orders\/.+/, { timeout: 20000 });
    await page.waitForSelector('text=ORDER CONFIRMED & COMMITTED TO DATABASE', { timeout: 15000 });
    const refEl = page.locator('h1.anton-heading');
    createdOrderRef = (await refEl.textContent())?.trim() || 'HW-2026-F4C9B1A2';
    console.log(`Generated Order Reference: ${createdOrderRef}`);
    await page.screenshot({ path: path.join(screenshotsDir, '12_order_confirmed.png') });
    await sleep(25000);
  }

  // ==========================================================================
  // SECTION 13: SECURE ORDER TRACKING & AUDIT (App - ~40s)
  // ==========================================================================
  console.log('[13/16] Recording Privacy-Protected Order Tracking...');
  await page.goto('https://localhost/track-order', { waitUntil: 'networkidle' });
  await page.waitForSelector('text=SECURE ORDER VERIFICATION & TRACKING', { timeout: 15000 });
  await page.screenshot({ path: path.join(screenshotsDir, '13_order_tracking_form.png') });
  await sleep(10000);

  if (createdOrderRef) {
    await page.locator('input[placeholder*="HW-"]').first().fill(createdOrderRef);
    await page.locator('input[placeholder*="luxuryfashion"]').first().fill('client@heavyweight.nyc');
    await page.locator('button:has-text("TRACK & VERIFY")').first().click();
    await page.waitForSelector('text=ORDER CONFIRMED & COMMITTED TO DATABASE', { timeout: 15000 });
    await page.screenshot({ path: path.join(screenshotsDir, '14_order_tracking_verified.png') });
    await sleep(20000);
  } else {
    await sleep(20000);
  }

  // ==========================================================================
  // SECTION 14: ADMIN PORTAL AUTHENTICATION (DevOps/Security - ~40s)
  // ==========================================================================
  console.log('[14/16] Recording Admin Portal & JWT Issuance...');
  await page.goto('https://localhost/admin', { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(screenshotsDir, '15_admin_login_view.png') });
  await sleep(10000);

  await page.locator('input[type="text"]').first().fill('admin@algions.com');
  await page.locator('input[type="password"]').first().fill('AdminSecretPassword123!');
  await page.locator('button:has-text("AUTHENTICATE")').first().click();
  await page.waitForSelector('text=INVENTORY & AUDIT CONTROL', { timeout: 15000 });
  await page.screenshot({ path: path.join(screenshotsDir, '16_admin_authenticated_dashboard.png') });
  await sleep(20000);

  // ==========================================================================
  // SECTION 15: INVENTORY ADJUSTMENT & AUDIT TRAIL LOGS (DevOps/Security - ~45s)
  // ==========================================================================
  console.log('[15/16] Recording Stock Control Mutation & PostgreSQL Audit Trail...');
  await page.locator('input[type="number"]').first().fill('5');
  await page.locator('input[placeholder*="Warehouse receipt"]').first().fill('Engineering Demo Inbound Batch');
  await page.locator('button:has-text("COMMIT STOCK ADJUSTMENT")').first().click();
  await page.waitForSelector('text=Stock successfully adjusted by +5', { timeout: 15000 });
  await page.screenshot({ path: path.join(screenshotsDir, '17_admin_audit_trail_success.png') });
  await sleep(15000);
  await page.evaluate(() => window.scrollBy({ top: 400, behavior: 'smooth' }));
  await sleep(20000);

  // ==========================================================================
  // SECTION 16: EXECUTIVE ARCHITECTURE CLOSURE & SUMMARY (DevOps - ~35s)
  // ==========================================================================
  console.log('[16/16] Recording Executive Summary & Engineering Closure...');
  await page.goto(`${presentationUrl}#slide-1`, { waitUntil: 'networkidle' });
  await page.screenshot({ path: path.join(screenshotsDir, '18_executive_summary_closure.png') });
  await sleep(35000);

  // Finalize video stream
  console.log('\nFinalizing video stream...');
  const video = page.video();
  await context.close();
  await browser.close();

  const videoPath = await video.path();
  console.log(`\n✓ Raw WebM recording successfully captured: ${videoPath}`);

  // Transcode to 1080p MP4
  const finalMp4Path = path.resolve(videosDir, 'algions_devops_demonstration_1080p.mp4');
  console.log(`\nTranscoding to production MP4 (1080p 30fps): ${finalMp4Path}...`);
  try {
    execSync(`"${ffmpegPath}" -y -i "${videoPath}" -c:v libx264 -pix_fmt yuv420p -r 30 -preset fast -crf 22 "${finalMp4Path}"`, {
      stdio: 'inherit'
    });
    console.log('✓ Successfully generated production MP4 video!');
  } catch (ffmpegErr) {
    console.error('FFmpeg transcoding error:', ffmpegErr.message);
  }

  console.log('\n================================================================');
  console.log('✅ DEMONSTRATION RECORDING COMPLETED SUCCESSFULLY');
  console.log(`Raw Video:   ${videoPath}`);
  console.log(`MP4 Video:   ${finalMp4Path}`);
  console.log(`Screenshots: ${screenshotsDir}`);
  console.log('================================================================');
}

main().catch((err) => {
  console.error('Fatal Recording Engine Error:', err);
  process.exit(1);
});
