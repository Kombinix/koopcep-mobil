#!/usr/bin/env python3
"""App Store Connect hazırlığı (GitHub Actions içinde çalışır).

1. Paket kimliği (bundle ID) kayıtlı değilse kaydeder ve takım kimliğini okur.
2. App Store Connect'te uygulama kaydının açılıp açılmadığına bakar.
3. Kayıt varsa TestFlight'ta "Ekip" adlı dahili test grubunu açar (her yeni sürüme kendiliğinden erişir)
   ve App Store Connect'teki kullanıcıları bu gruba ekler. Bu adım başarısız olursa yalnızca uyarı verir.

Girdi (ortam değişkenleri): ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_YOLU (.p8 dosyasının yolu), PAKET.
Çıktı (GITHUB_OUTPUT): takim=<takım kimliği>, kayit=var|yok.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

API = 'https://api.appstoreconnect.apple.com'
GRUP_ADI = 'Ekip'


def jeton():
    simdi = int(time.time())
    return jwt.encode(
        {'iss': os.environ['ASC_ISSUER_ID'], 'iat': simdi, 'exp': simdi + 900, 'aud': 'appstoreconnect-v1'},
        open(os.environ['ASC_KEY_YOLU'], encoding='utf-8').read(),
        algorithm='ES256',
        headers={'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'},
    )


def ist(yontem, yol, govde=None):
    istek = urllib.request.Request(
        API + yol,
        method=yontem,
        data=json.dumps(govde).encode() if govde is not None else None,
        headers={'Authorization': 'Bearer ' + jeton(), 'Content-Type': 'application/json'},
    )
    try:
        with urllib.request.urlopen(istek, timeout=60) as yanit:
            icerik = yanit.read()
            return yanit.status, (json.loads(icerik) if icerik else {})
    except urllib.error.HTTPError as hata:
        try:
            return hata.code, json.load(hata)
        except ValueError:
            return hata.code, {}


def neden(govde):
    return '; '.join(h.get('detail') or h.get('title') or '' for h in govde.get('errors', [])) or 'ayrıntı yok'


def dur(mesaj):
    print('::error::' + mesaj)
    sys.exit(1)


def uyar(mesaj):
    print('::warning::' + mesaj)


def test_grubunu_hazirla(uygulama_id):
    """Dahili test grubunu açar ve App Store Connect kullanıcılarını ekler. Hata işi durdurmaz."""
    kod, govde = ist('GET', f'/v1/apps/{uygulama_id}/betaGroups?limit=50')
    if kod != 200:
        uyar(f'TestFlight grupları okunamadı ({kod}): {neden(govde)}')
        return
    grup = next((g for g in govde.get('data', []) if g['attributes'].get('isInternalGroup')), None)
    if grup is None:
        kod, govde = ist('POST', '/v1/betaGroups', {'data': {
            'type': 'betaGroups',
            'attributes': {'name': GRUP_ADI, 'isInternalGroup': True, 'hasAccessToAllBuilds': True},
            'relationships': {'app': {'data': {'type': 'apps', 'id': uygulama_id}}},
        }})
        if kod not in (200, 201):
            uyar(f'TestFlight dahili grubu açılamadı ({kod}): {neden(govde)}')
            return
        grup = govde['data']
        print('TestFlight dahili grubu açıldı:', GRUP_ADI)
    else:
        print('TestFlight dahili grubu var:', grup['attributes'].get('name'))

    kod, govde = ist('GET', '/v1/users?limit=50')
    if kod != 200:
        uyar(f'App Store Connect kullanıcıları okunamadı ({kod}): {neden(govde)}')
        return
    for kullanici in govde.get('data', []):
        nitelik = kullanici['attributes']
        eposta = nitelik.get('username')
        if not eposta:
            continue
        kod, yanit = ist('POST', '/v1/betaTesters', {'data': {
            'type': 'betaTesters',
            'attributes': {'email': eposta, 'firstName': nitelik.get('firstName') or '',
                           'lastName': nitelik.get('lastName') or ''},
            'relationships': {'betaGroups': {'data': [{'type': 'betaGroups', 'id': grup['id']}]}},
        }})
        if kod in (200, 201):
            print('Test grubuna eklendi:', eposta)
        elif kod == 409:
            print('Zaten test grubunda:', eposta)
        else:
            uyar(f'{eposta} test grubuna eklenemedi ({kod}): {neden(yanit)}')


def bildirim_yetenegini_ac(paket_id):
    """Paket kimliğinde "Push Notifications" yeteneğini açar (iPhone bildirimleri). Hata işi durdurmaz."""
    kod, govde = ist('GET', f'/v1/bundleIds/{paket_id}/bundleIdCapabilities?limit=50')
    if kod != 200:
        uyar(f'Paket yetenekleri okunamadı ({kod}): {neden(govde)}')
        return
    if any(y['attributes'].get('capabilityType') == 'PUSH_NOTIFICATIONS' for y in govde.get('data', [])):
        print('Bildirim yeteneği açık.')
        return
    kod, govde = ist('POST', '/v1/bundleIdCapabilities', {'data': {
        'type': 'bundleIdCapabilities',
        'attributes': {'capabilityType': 'PUSH_NOTIFICATIONS'},
        'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': paket_id}}},
    }})
    if kod in (200, 201):
        print('Bildirim yeteneği açıldı (Push Notifications).')
    else:
        uyar(f'Bildirim yeteneği açılamadı ({kod}): {neden(govde)}')


def main():
    paket = os.environ['PAKET']

    kod, govde = ist('GET', '/v1/bundleIds?' + urllib.parse.urlencode(
        {'filter[identifier]': paket, 'fields[bundleIds]': 'identifier,seedId,name', 'limit': 200}))
    if kod == 401:
        dur('App Store Connect anahtarı kabul edilmedi. ASC_KEY_ID, ASC_ISSUER_ID ve ASC_KEY_P8 değerlerini kontrol et.')
    if kod == 403:
        dur('Anahtarın yetkisi yetmiyor: anahtar "Admin" erişimiyle oluşturulmalı. (' + neden(govde) + ')')
    if kod != 200:
        dur(f'Paket kimlikleri okunamadı ({kod}): {neden(govde)}')

    # Süzgeç benzer adları da getirir; tam eşleşen aranır.
    kayit = next((b for b in govde.get('data', []) if b['attributes']['identifier'] == paket), None)
    if kayit is None:
        kod, govde = ist('POST', '/v1/bundleIds', {'data': {'type': 'bundleIds', 'attributes': {
            'identifier': paket, 'name': 'KoopCep', 'platform': 'IOS'}}})
        if kod not in (200, 201):
            dur(f'Paket kimliği kaydedilemedi ({kod}): {neden(govde)}')
        kayit = govde['data']
        print('Paket kimliği kaydedildi:', paket)
    else:
        print('Paket kimliği zaten kayıtlı:', paket)

    bildirim_yetenegini_ac(kayit['id'])

    takim = kayit['attributes'].get('seedId') or ''
    if not takim:
        dur('Takım kimliği okunamadı.')

    kod, govde = ist('GET', '/v1/apps?' + urllib.parse.urlencode({'filter[bundleId]': paket, 'fields[apps]': 'name,bundleId'}))
    if kod != 200:
        dur(f'Uygulama kayıtları okunamadı ({kod}): {neden(govde)}')
    uygulama = next((u for u in govde.get('data', []) if u['attributes'].get('bundleId') == paket), None)
    print('App Store Connect uygulama kaydı:', 'var' if uygulama else 'yok')
    if uygulama:
        test_grubunu_hazirla(uygulama['id'])

    with open(os.environ['GITHUB_OUTPUT'], 'a', encoding='utf-8') as cikti:
        cikti.write(f'takim={takim}\nkayit={"var" if uygulama else "yok"}\n')


if __name__ == '__main__':
    main()
