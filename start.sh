#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPENCODE_WEB_DIR="/home/runner/work/_temp/omgithub-web"
PORT="${PORT:-3000}"
export PROJECT_DIR OPENCODE_WEB_DIR PORT
cd "$PROJECT_DIR"

run() {
  /usr/bin/time -p "$@"
}

[[ "$PORT" =~ ^[0-9]+$ ]] || { echo "PORT must be numeric: $PORT" >&2; exit 1; }
run mkdir -p "$OPENCODE_WEB_DIR"

if [[ -f "$PROJECT_DIR/package.json" ]]; then
  if [[ -f "$PROJECT_DIR/package-lock.json" ]]; then
    run npm ci --no-audit --no-fund
  else
    run npm install --no-audit --no-fund
  fi
  HAS_BUILD="$(run node -e 'const p=require(process.argv[1]); process.stdout.write(p.scripts?.build ? "yes" : "no")' "$PROJECT_DIR/package.json")"
  if [[ "$HAS_BUILD" == yes ]]; then
    run npm run build
  fi
fi

if [[ -f "$PROJECT_DIR/dist/index.html" ]]; then
  STATIC_DIR="$PROJECT_DIR/dist"
elif [[ -f "$PROJECT_DIR/index.html" ]]; then
  STATIC_DIR="$PROJECT_DIR"
else
  echo "No built static site found. Add index.html or a package.json build script that creates dist/index.html." >&2
  exit 1
fi

export STATIC_DIR
run node -e 'const fs=require("node:fs"); const p=require("node:path"); const target=p.join(process.env.OPENCODE_WEB_DIR,"deployment-output.json"); fs.writeFileSync(target,JSON.stringify({project:process.env.PROJECT_DIR,directory:process.env.STATIC_DIR})+"\n");' 

# Keep the server in the foreground so the controller can monitor its lifecycle.
run node -e '
const http=require("node:http"), fs=require("node:fs"), path=require("node:path");
const root=path.resolve(process.env.STATIC_DIR);
const mime={".html":"text/html; charset=utf-8",".css":"text/css; charset=utf-8",".js":"application/javascript; charset=utf-8",".mjs":"application/javascript; charset=utf-8",".json":"application/json; charset=utf-8",".svg":"image/svg+xml",".png":"image/png",".jpg":"image/jpeg",".webp":"image/webp",".woff2":"font/woff2"};
http.createServer((req,res)=>{let pathname; try{pathname=decodeURIComponent(new URL(req.url,"http://localhost").pathname)}catch{res.writeHead(400).end("Bad request");return}
let file=path.resolve(root,"."+pathname); if(file!==root&&!file.startsWith(root+path.sep)){res.writeHead(403).end("Forbidden");return}
try{if(fs.statSync(file).isDirectory())file=path.join(file,"index.html");const body=fs.readFileSync(file);res.writeHead(200,{"Content-Type":mime[path.extname(file)]||"application/octet-stream","Cache-Control":"no-cache"});res.end(body)}catch{if(path.extname(pathname)){res.writeHead(404).end("Not found");return}try{res.writeHead(200,{"Content-Type":mime[".html"]});res.end(fs.readFileSync(path.join(root,"index.html")))}catch{res.writeHead(404).end("Not found")}}
}).listen(Number(process.env.PORT),"0.0.0.0",()=>console.log(`Serving ${root} on port ${process.env.PORT}`));
' 
