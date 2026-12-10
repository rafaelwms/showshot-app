import sys, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R="/home/rafaelwms/development/flutter/bin/cache/artifacts/material_fonts/"
def F(sz,b=False): return ImageFont.truetype(R+("Roboto-Bold.ttf" if b else "Roboto-Regular.ttf"),int(sz))
PLAT=os.environ.get("PLAT","mac")
RAW="/tmp/store/raw/" if PLAT=="mac" else "/tmp/store/rawwin/"; OUT="/tmp/store/out/"
CY=(34,211,238); VI=(124,92,255)

T={"pt":{
 "home":("Capture do seu jeito","Área, janela, tela inteira, texto e QR Code, cada um com seu atalho."),
 "editor":("Anote com as ferramentas certas","Setas, formas, números, desfoque e mais, tudo a um clique."),
 "ocr":("Copie o texto de qualquer imagem","Reconhecimento de texto no próprio computador."),
 "qr":("Leia QR Codes na hora","Abra o link no navegador ou copie. Você decide."),
 "new":"NOVO","tools":"OCR · QR","copied":"Texto copiado"},
 "en":{
 "home":("Capture it your way","Area, window, full screen, text and QR code, each with its own shortcut."),
 "editor":("Annotate with the right tools","Arrows, shapes, numbers, blur and more, one click away."),
 "ocr":("Copy text from any image","Text recognition on your own computer."),
 "qr":("Read QR codes instantly","Open the link in your browser or copy it. You decide."),
 "new":"NEW","tools":"OCR · QR","copied":"Text copied"}}

def background(W,H):
    bg=Image.new("RGB",(W,H),(12,14,32)); px=bg.load()
    top=(14,16,40); bot=(32,26,84)
    for y in range(H):
        t=y/H; c=tuple(int(top[i]+(bot[i]-top[i])*t) for i in range(3))
        ImageDraw.Draw(bg).line((0,y,W,y),fill=c)
    glow=Image.new("RGB",(W,H),(0,0,0)); g=ImageDraw.Draw(glow)
    g.ellipse((-W*0.2,-H*0.5,W*0.55,H*0.4),fill=tuple(int(v*0.55) for v in VI))
    g.ellipse((W*0.5,H*0.55,W*1.2,H*1.4),fill=tuple(int(v*0.30) for v in CY))
    glow=glow.filter(ImageFilter.GaussianBlur(W*0.08))
    from PIL import ImageChops
    return ImageChops.add(bg,glow)

def rounded(im,r):
    m=Image.new("L",im.size,0); ImageDraw.Draw(m).rounded_rectangle((0,0,im.width-1,im.height-1),r,fill=255)
    out=im.convert("RGBA"); out.putalpha(m); return out

def paste_shadow(canvas,card,xy,blur,off=0.012):
    W,H=canvas.size; sh=Image.new("RGBA",canvas.size,(0,0,0,0))
    ImageDraw.Draw(sh).rounded_rectangle((xy[0],xy[1]+int(H*off),xy[0]+card.width,xy[1]+card.height+int(H*off)),int(card.width*0.012),fill=(0,0,0,170))
    sh=sh.filter(ImageFilter.GaussianBlur(blur)); canvas.alpha_composite(sh); canvas.alpha_composite(card,xy)

def chip(d,xy,text,font,fill,fg):
    x,y=xy; w=d.textlength(text,font=font); h=font.size
    d.rounded_rectangle((x,y,x+w+h*1.1,y+h*1.7),h,fill=fill); d.text((x+h*0.55,y+h*0.32),text,font=font,fill=fg)
    return x+w+h*1.1

def emphasize_editor(im,lang):
    ov=Image.new("RGBA",im.size,(0,0,0,0)); d=ImageDraw.Draw(ov)
    if PLAT=="mac": ring=(26,1252,136,1404); chip_xy=(158,1262); txt_xy=(160,1336)
    else: ring=(20,1350,142,1522); chip_xy=(286,1402); txt_xy=(288,1460)
    for k,a_ in ((26,40),(16,70),(8,120)):
        d.rounded_rectangle((ring[0]-k,ring[1]-k,ring[2]+k,ring[3]+k),44+k,outline=CY+(a_,),width=8)
    d.rounded_rectangle(ring,44,outline=CY+(255,),width=7)
    fs=F(30,True)
    if PLAT!="mac":
        d.line((142,1436,262,1436),fill=CY+(255,),width=6)
        d.rounded_rectangle((262,1384,602,1520),36,fill=(14,16,40,245),outline=CY+(255,),width=4)
    chip(d,chip_xy,T[lang]["new"],fs,CY+(255,),(8,20,40))
    d.text(txt_xy,T[lang]["tools"],font=F(42,True),fill=(255,255,255,255))
    return Image.alpha_composite(im.convert("RGBA"),ov)

def emphasize_ocr(im,lang):
    ov=Image.new("RGBA",im.size,(0,0,0,0)); d=ImageDraw.Draw(ov)
    r=(684,610,2300,1060) if PLAT=='mac' else (542,684,2457,1218)
    d.rectangle(r,fill=CY+(34,)); d.rectangle(r,outline=CY+(255,),width=6)
    for (x,y) in ((r[0],r[1]),(r[2],r[1]),(r[0],r[3]),(r[2],r[3])): d.rectangle((x-12,y-12,x+12,y+12),fill=(255,255,255,255),outline=CY+(255,),width=4)
    f=F(46,True); txt=T[lang]["copied"]; w=d.textlength(txt,font=f)
    h=86; x1=r[2]; x0=x1-w-150; y0=r[1]-h-34
    d.rounded_rectangle((x0,y0,x1,y0+h),h//2,fill=(20,24,48,245),outline=CY+(255,),width=4)
    cx=x0+52; cy=y0+h//2
    d.line((cx-14,cy,cx-4,cy+12,cx+16,cy-12),fill=CY+(255,),width=7,joint="curve")
    d.text((x0+96,y0+14),txt,font=f,fill=(255,255,255,255))
    return Image.alpha_composite(im.convert("RGBA"),ov)

def fonts_fit(d,text,size,maxw,bold):
    s=size
    while d.textlength(text,font=F(s,bold))>maxw and s>20: s-=2
    return F(s,bold)

def compose(scene,lang,W,H):
    raw=Image.open(RAW+f"raw_{scene}_{lang}.png").convert("RGBA")
    if scene=="home": raw=raw.crop((0,0,1262,1410 if PLAT=="mac" else 1420))
    if scene=="editor": raw=emphasize_editor(raw,lang)
    if scene=="ocr": raw=emphasize_ocr(raw,lang)
    canvas=background(W,H).convert("RGBA"); d=ImageDraw.Draw(canvas)
    title,sub=T[lang][scene]
    if scene=="home":
        # split: text left, tall card right
        pad=int(W*0.055); tw=int(W*0.36)
        ft=fonts_fit(d,title,H*0.12,tw,True)
        # wrap subtitle
        fsub=F(H*0.038); words=sub.split(); lines=[]; cur=""
        for w_ in words:
            t=(cur+" "+w_).strip()
            if d.textlength(t,font=fsub)<=tw: cur=t
            else: lines.append(cur); cur=w_
        lines.append(cur)
        block=ft.size*1.25+len(lines)*fsub.size*1.4
        y=(H-block)/2
        d.text((pad,y),title,font=ft,fill=(255,255,255)); y+=ft.size*1.35
        for ln in lines: d.text((pad,y),ln,font=fsub,fill=(190,198,235)); y+=fsub.size*1.4
        ch=int(H*0.84); sc=ch/raw.height; card=raw.resize((int(raw.width*sc),ch),Image.LANCZOS)
        card=rounded(card,int(ch*0.03)); x=W-int(W*0.045)-card.width; paste_shadow(canvas,card,(x,(H-ch)//2),W*0.012)
    else:
        ft=fonts_fit(d,title,H*0.082,W*0.9,True); fsub=fonts_fit(d,sub,H*0.036,W*0.9,False)
        ty=int(H*0.05)
        d.text(((W-d.textlength(title,font=ft))/2,ty),title,font=ft,fill=(255,255,255))
        d.text(((W-d.textlength(sub,font=fsub))/2,ty+ft.size*1.3),sub,font=fsub,fill=(190,198,235))
        top=int(ty+ft.size*1.3+fsub.size*1.9)
        availh=H-top-int(H*0.05); availw=int(W*0.92)
        sc=min(availh/raw.height,availw/raw.width)
        card=rounded(raw.resize((int(raw.width*sc),int(raw.height*sc)),Image.LANCZOS),int(raw.width*sc*0.014))
        paste_shadow(canvas,card,((W-card.width)//2,top+(availh-card.height)//2),W*0.012)
    return canvas.convert("RGB")

if __name__=="__main__":
    scenes=["home","editor","ocr","qr"]
    store=sys.argv[1]  # mac | ms
    sizes={"mac":[(2880,1800),(1440,900)],"ms":[(3840,2160),(1920,1080)]}[store]
    for lang in("pt","en"):
        for i,sc in enumerate(scenes,1):
            big=compose(sc,lang,*sizes[0])
            for (w,h) in sizes:
                im=big if (w,h)==sizes[0] else big.resize((w,h),Image.LANCZOS)
                os.makedirs(OUT+f"{store}/{lang}",exist_ok=True)
                im.save(OUT+f"{store}/{lang}/{i}-{sc}_{w}x{h}.png",optimize=True)
    print("ok")
