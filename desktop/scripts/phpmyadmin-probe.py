import configparser
import html
import http.cookiejar
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

config = configparser.ConfigParser()
config.read_string(sys.stdin.read())
password = config["client"]["password"]
base = "http://127.0.0.1:8080/phpmyadmin/"
cookies = http.cookiejar.CookieJar()
client = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPCookieProcessor(cookies))

def request(path="", data=None, headers=None):
    payload = urllib.parse.urlencode(data).encode() if data is not None else None
    try:
        with client.open(urllib.request.Request(base + path, data=payload, headers=headers or {}), timeout=15) as result:
            return result.status, result.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as error:
        return error.code, error.read().decode("utf-8", errors="replace")

def token(page):
    found = re.search(r'name="token"[^>]*value="([^"]+)"', page)
    if not found:
        found = re.search(r'"token"\s*:\s*"([^"]+)"', page)
    if not found:
        raise RuntimeError("No aparece token CSRF")
    return html.unescape(found.group(1))

status, page = request()
if status != 200 or 'name="pma_username"' not in page:
    raise RuntimeError("Formulario de login ausente, HTTP " + str(status))
status, logged = request("index.php", {"pma_username":"root", "pma_password":password, "server":"1", "target":"index.php", "token":token(page)})
if status != 200 or 'name="pma_username"' in logged:
    raise RuntimeError("Login fallido, HTTP " + str(status))
status, query = request("index.php?route=/server/sql", {"server":"1", "token":token(logged), "sql_query":"SELECT 8675309 AS nexum_probe", "ajax_request":"true"})
if status != 200 or "8675309" not in query:
    raise RuntimeError("Consulta SQL fallida, HTTP " + str(status))
for path in ["config.inc.php", "setup/", "vendor/autoload.php", "libraries/classes/Core.php", "composer.json"]:
    status, _ = request(path)
    if status not in (403,404):
        raise RuntimeError("Ruta interna accesible: " + path + ", HTTP " + str(status))
status, _ = request(headers={"Host":"foreign.invalid"})
if status != 403:
    raise RuntimeError("Host ajeno aceptado, HTTP " + str(status))
assets = re.findall(r'(?:src|href)="([^"]+\.(?:css|js)(?:\?[^"]*)?)"', page)
for asset in assets[:6]:
    asset = html.unescape(asset)
    if asset.startswith(("http", "//")):
        continue
    status, _ = request(asset.lstrip("./"))
    if status != 200:
        raise RuntimeError("Recurso fallido, HTTP " + str(status))
status, logout = request("index.php?route=/logout", {"server":"1", "token":token(logged)})
if status != 200 or 'name="pma_username"' not in logout:
    raise RuntimeError("Cierre de sesión fallido, HTTP " + str(status))
print("Login, consulta SQL, recursos, logout, rutas privadas y Host comprobados.")
