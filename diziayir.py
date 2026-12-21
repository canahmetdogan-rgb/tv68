#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import argparse, os, re, sys, glob, urllib.request, urllib.error
from concurrent.futures import ThreadPoolExecutor, as_completed

VARSAYILAN_URL = "https://raw.githubusercontent.com/kimbumuratyavuz/capcanli/refs/heads/main/dizi.m3u"
YASAKLI = r'\/\\:*?"<>|'
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120.0 Safari/537.36"

def dosya_adi_temizle(grup):
    ad = grup.strip() or "Grupsuz"
    for ch in YASAKLI:
        ad = ad.replace(ch, "-")
    ad = "".join(c for c in ad if ord(c) >= 32).strip().strip(".")
    ad = re.sub(r"\s+", " ", ad)
    ad = re.sub(r"-+", "-", ad)
    return (ad[:80].rstrip(" -.") or "Grupsuz")

def grup_bul(extinf):
    m = re.search(r'group-title="([^"]*)"', extinf) or re.search(r"group-title='([^']*)'", extinf)
    return m.group(1).strip() if m and m.group(1).strip() else None

def m3u_indir(url):
    print(f"İndiriliyor: {url}")
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read().decode("utf-8-sig", errors="ignore")

def bloklara_ayir(metin):
    bloklar, extgrp, grup, bekleyen = [], None, None, []
    for satir in metin.splitlines():
        s = satir.strip()
        if not s or s.startswith("#EXTM3U"):
            continue
        if s.startswith("#EXTGRP:"):
            extgrp = s[8:].strip() or None
            continue
        if s.startswith("#EXTINF"):
            grup = grup_bul(s) or extgrp or "Grupsuz"
            bekleyen = [satir]
            continue
        if s.startswith("#"):
            if bekleyen:
                bekleyen.append(satir)
            continue
        if bekleyen:
            bekleyen.append(satir)
            bloklar.append({"grup": grup, "satirlar": bekleyen, "url": s})
            bekleyen = []
    return bloklar

def calisiyor_mu(blok):
    url = blok["url"]
    if not url.startswith("http"):
        return False
    headers = {"User-Agent": UA, "Range": "bytes=0-2047"}
    # EXTVLCOPT içindeki referrer / user-agent varsa kullan
    for s in blok["satirlar"]:
        if "http-referrer=" in s:
            headers["Referer"] = s.split("http-referrer=", 1)[1].strip()
        if "http-user-agent=" in s:
            headers["User-Agent"] = s.split("http-user-agent=", 1)[1].strip()
    for _ in range(2):  # 1 tekrar dene
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=10) as r:
                if r.status not in (200, 206):
                    continue
                data = r.read(2048)
                if ".m3u8" in url.split("?")[0].lower():
                    return b"#EXTM3U" in data or b"#EXT-X-" in data
                return len(data) > 0
        except Exception:
            continue
    return False

def ayir(metin, out_dir, prefix, workers):
    bloklar = bloklara_ayir(metin)
    print(f"Toplam {len(bloklar)} kayit, calisanlar kontrol ediliyor...")

    calisanlar = []
    with ThreadPoolExecutor(max_workers=workers) as ex:
        gelecek = {ex.submit(calisiyor_mu, b): b for b in bloklar}
        for i, f in enumerate(as_completed(gelecek), 1):
            b = gelecek[f]
            if f.result():
                calisanlar.append(b)
            if i % 100 == 0:
                print(f"  {i}/{len(bloklar)} kontrol, calisan: {len(calisanlar)}")

    # Orijinal sirayi koru
    sira_map = {id(b): i for i, b in enumerate(bloklar)}
    calisanlar.sort(key=lambda b: sira_map[id(b)])

    gruplar, sira = {}, []
    for b in calisanlar:
        if b["grup"] not in gruplar:
            gruplar[b["grup"]] = []
            sira.append(b["grup"])
        gruplar[b["grup"]].extend(b["satirlar"])

    # ESKILERI SIL: calismayan grup dosyasi da boylece gider
    os.makedirs(out_dir, exist_ok=True)
    for eski in glob.glob(os.path.join(out_dir, f"{prefix}.*.m3u")):
        os.remove(eski)
        print(f"SILINDI (eski): {eski}")

    ozet, kullanilan = [], set()
    for grup in sira:
        temiz = dosya_adi_temizle(grup)
        ad = f"{prefix}.{temiz}.m3u"
        n = 2
        while ad.lower() in kullanilan:
            ad = f"{prefix}.{temiz}-{n}.m3u"; n += 1
        kullanilan.add(ad.lower())
        yol = os.path.join(out_dir, ad)
        with open(yol, "w", encoding="utf-8") as f:
            f.write("#EXTM3U\n" + "\n".join(gruplar[grup]) + "\n")
        adet = sum(1 for x in gruplar[grup] if x.strip().startswith("#EXTINF"))
        ozet.append((grup, adet, ad))
        print(f"  {adet:4d} calisan -> {yol}")

    with open(os.path.join(out_dir, "_GRUPLAR.txt"), "w", encoding="utf-8") as f:
        f.write(f"Toplam grup: {len(ozet)}\nCalisan kayit: {len(calisanlar)}/{len(bloklar)}\n\n")
        for grup, adet, ad in ozet:
            f.write(f"{adet:4d} | {grup} | {ad}\n")
    print(f"\nBITTI: {len(ozet)} grup, {len(calisanlar)} calisan / {len(bloklar)} toplam")

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--url", default=VARSAYILAN_URL)
    p.add_argument("--file", default=None)
    p.add_argument("--out", default="cikti")
    p.add_argument("--prefix", default="dizi")
    p.add_argument("--workers", type=int, default=20)
    a = p.parse_args()
    if a.file:
        metin = open(a.file, encoding="utf-8-sig", errors="ignore").read()
    else:
        try:
            metin = m3u_indir(a.url)
        except Exception as e:
            print(f"HATA, eski dosyalar silinmedi: {e}", file=sys.stderr); sys.exit(1)
    ayir(metin, a.out, a.prefix, a.workers)

if __name__ == "__main__":
    main()
