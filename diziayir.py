#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import argparse, os, re, sys, glob, unicodedata, urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed

VARSAYILAN_URL = "https://raw.githubusercontent.com/kimbumuratyavuz/capcanli/refs/heads/main/dizi.m3u"
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120.0 Safari/537.36"
TR = str.maketrans("çÇğĞıİöÖşŞüÜ", "cCgGiIoOsSuU")

def slug_yap(grup):
    ad = grup.strip()
    if "|" in ad:
        ad = ad.split("|")[-1]
    ad = ad.translate(TR)
    ad = unicodedata.normalize("NFKD", ad).encode("ascii", "ignore").decode()
    ad = ad.lower()
    ad = re.sub(r"[^a-z0-9]", "", ad)
    return ad[:80] or "grupsuz"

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
    for s in blok["satirlar"]:
        if "http-referrer=" in s:
            headers["Referer"] = s.split("http-referrer=", 1)[1].strip()
        if "http-user-agent=" in s:
            headers["User-Agent"] = s.split("http-user-agent=", 1)[1].strip()
    for _ in range(2):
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

def ayir(metin, out_dir, workers, min_bolum):
    bloklar = bloklara_ayir(metin)
    print(f"Toplam {len(bloklar)} kayit, kontrol ediliyor...")

    calisanlar = []
    with ThreadPoolExecutor(max_workers=workers) as ex:
        gelecek = {ex.submit(calisiyor_mu, b): b for b in bloklar}
        for i, f in enumerate(as_completed(gelecek), 1):
            if f.result():
                calisanlar.append(gelecek[f])
            if i % 100 == 0:
                print(f"  {i}/{len(bloklar)} kontrol, calisan: {len(calisanlar)}")

    sira_map = {id(b): i for i, b in enumerate(bloklar)}
    calisanlar.sort(key=lambda b: sira_map[id(b)])

    gruplar, sira = {}, []
    for b in calisanlar:
        if b["grup"] not in gruplar:
            gruplar[b["grup"]] = []
            sira.append(b["grup"])
        gruplar[b["grup"]].append(b)

    atlanan = [g for g in sira if len(gruplar[g]) < min_bolum]
    sira = [g for g in sira if len(gruplar[g]) >= min_bolum]
    for g in atlanan:
        print(f"ATLANDI ({len(gruplar[g])} calisan bolum < {min_bolum}): {g}")

    os.makedirs(out_dir, exist_ok=True)
    for eski in glob.glob(os.path.join(out_dir, "**", "*.m3u"), recursive=True):
        os.remove(eski)

    ozet, kullanilan = [], set()
    for grup in sira:
        slug = slug_yap(grup)
        harf = slug[0] if slug[0].isalpha() else "0-9"
        goreceli = f"{harf}/{slug}.m3u"
        n = 2
        while goreceli in kullanilan:
            goreceli = f"{harf}/{slug}{n}.m3u"
            n += 1
        kullanilan.add(goreceli)
        yol = os.path.join(out_dir, goreceli)
        os.makedirs(os.path.dirname(yol), exist_ok=True)
        satirlar = []
        for b in gruplar[grup]:
            satirlar.extend(b["satirlar"])
        with open(yol, "w", encoding="utf-8") as f:
            f.write("#EXTM3U\n" + "\n".join(satirlar) + "\n")
        ozet.append((grup, len(gruplar[grup]), goreceli))
        print(f"  {len(gruplar[grup]):4d} bolum -> {out_dir}/{goreceli}")

    for klasor in glob.glob(os.path.join(out_dir, "*")):
        if os.path.isdir(klasor) and not os.listdir(klasor):
            os.rmdir(klasor)

    with open(os.path.join(out_dir, "_GRUPLAR.txt"), "w", encoding="utf-8") as f:
        f.write(f"Toplam dizi: {len(ozet)} (min {min_bolum} calisan bolum)\n\n")
        for grup, adet, goreceli in sorted(ozet, key=lambda x: x[2]):
            f.write(f"{adet:4d} | {goreceli} | {grup}\n")
    print(f"\nBITTI: {len(ozet)} dizi yazildi, {len(atlanan)} dizi atlandi")

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--url", default=VARSAYILAN_URL)
    p.add_argument("--file", default=None)
    p.add_argument("--out", default="dizi")
    p.add_argument("--workers", type=int, default=30)
    p.add_argument("--min", type=int, default=10, dest="min_bolum")
    a = p.parse_args()
    if a.file:
        metin = open(a.file, encoding="utf-8-sig", errors="ignore").read()
    else:
        try:
            metin = m3u_indir(a.url)
        except Exception as e:
            print(f"HATA, eski dosyalar silinmedi: {e}", file=sys.stderr)
            sys.exit(1)
    ayir(metin, a.out, a.workers, a.min_bolum)

if __name__ == "__main__":
    main()
