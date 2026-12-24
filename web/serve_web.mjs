import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const WEB_DIR = path.resolve(__dirname, '..', 'builds', 'web');
const PORT = Number(process.env.PORT || 8088);

const MIME_TYPES = {
	'.html': 'text/html; charset=utf-8',
	'.js': 'application/javascript; charset=utf-8',
	'.wasm': 'application/wasm',
	'.pck': 'application/octet-stream',
	'.png': 'image/png',
	'.svg': 'image/svg+xml',
	'.ico': 'image/x-icon',
	'.json': 'application/json; charset=utf-8',
};

const COMPRESSIBLE_EXTS = new Set(['.html', '.js', '.wasm', '.pck', '.svg', '.json']);
const gzipCache = new Map();

// Pre-compress WebAssembly & PCK assets at startup so remote friends download ~12 MB instead of ~49 MB!
console.log(`[Reactor Architect Web] Pre-compressing WebGL assets from ${WEB_DIR}...`);
for (const name of fs.readdirSync(WEB_DIR)) {
	const ext = path.extname(name).toLowerCase();
	const fullPath = path.join(WEB_DIR, name);
	if (!fs.statSync(fullPath).isFile()) continue;
	if (COMPRESSIBLE_EXTS.has(ext)) {
		const raw = fs.readFileSync(fullPath);
		const gz = zlib.gzipSync(raw, { level: 6 });
		gzipCache.set(fullPath, { raw, gz, mtime: fs.statSync(fullPath).mtimeMs });
		const rawMB = (raw.length / 1048576).toFixed(2);
		const gzMB = (gz.length / 1048576).toFixed(2);
		console.log(`  - ${name}: ${rawMB} MB -> ${gzMB} MB (gzip)`);
	}
}

const server = http.createServer((req, res) => {
	const urlPath = decodeURIComponent((req.url || '/').split('?')[0]);
	const relPath = urlPath === '/' ? 'index.html' : urlPath.replace(/^\/+/, '');
	const safePath = path.normalize(path.join(WEB_DIR, relPath));

	if (!safePath.startsWith(WEB_DIR) || !fs.existsSync(safePath) || !fs.statSync(safePath).isFile()) {
		res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
		res.end('404 Not Found');
		return;
	}

	const ext = path.extname(safePath).toLowerCase();
	const mime = MIME_TYPES[ext] || 'application/octet-stream';
	const acceptEncoding = String(req.headers['accept-encoding'] || '');
	const cached = gzipCache.get(safePath);

	const headers = {
		'Content-Type': mime,
		'Cache-Control': ext === '.html' ? 'no-cache' : 'public, max-age=3600',
		'Vary': 'Accept-Encoding',
	};

	if (cached && acceptEncoding.includes('gzip')) {
		headers['Content-Encoding'] = 'gzip';
		headers['Content-Length'] = cached.gz.length;
		res.writeHead(200, headers);
		if (req.method === 'HEAD') {
			res.end();
		} else {
			res.end(cached.gz);
		}
		return;
	}

	const body = cached ? cached.raw : fs.readFileSync(safePath);
	headers['Content-Length'] = body.length;
	res.writeHead(200, headers);
	if (req.method === 'HEAD') {
		res.end();
	} else {
		res.end(body);
	}
});

server.on('error', (err) => {
	if (err && err.code === 'EADDRINUSE') {
		console.log(`[Reactor Architect Web] Gzip WebGL server is already running on http://127.0.0.1:${PORT}`);
		process.exit(0);
	}
	console.error(err);
	process.exit(1);
});

server.listen(PORT, '127.0.0.1', () => {
	console.log(`[Reactor Architect Web] Gzip WebGL server listening on http://127.0.0.1:${PORT}`);
});
