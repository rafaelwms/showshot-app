from PIL import Image, ImageDraw, ImageFont
R="/home/rafaelwms/development/flutter/bin/cache/artifacts/material_fonts/"
def F(sz,b=False): return ImageFont.truetype(R+("Roboto-Bold.ttf" if b else "Roboto-Regular.ttf"),sz)
W,H=1600,1000
BG=(246,248,251); INK=(28,36,52); MUT=(110,122,142); LINE=(226,231,239); BLUE=(52,104,235)

def rr(d,box,r,fill,outline=None): d.rounded_rectangle(box,r,fill=fill,outline=outline)

def dashboard(lang):
    t={"pt":dict(app="Aurora Painel",nav=["Visão geral","Pedidos","Clientes","Relatórios","Ajustes"],h="Visão geral",
        k=[("Receita","R$ 128.430","+12,4%"),("Pedidos","1.842","+5,1%"),("Clientes","624","+8,9%"),("Conversão","3,6%","-0,4%")],
        ch="Receita por mês",tb="Pedidos recentes",cols=["Pedido","Cliente","Valor","Status"],
        rows=[("#10482","Marina Costa","R$ 1.240,00","Pago"),("#10481","Lucas Prado","R$ 389,90","Enviado"),("#10480","Ana Duarte","R$ 2.015,50","Pago"),("#10479","Rafael Lima","R$ 74,00","Pendente"),("#10478","Julia Reis","R$ 560,00","Enviado")]),
        "en":dict(app="Aurora Dashboard",nav=["Overview","Orders","Customers","Reports","Settings"],h="Overview",
        k=[("Revenue","$ 128,430","+12.4%"),("Orders","1,842","+5.1%"),("Customers","624","+8.9%"),("Conversion","3.6%","-0.4%")],
        ch="Revenue by month",tb="Recent orders",cols=["Order","Customer","Amount","Status"],
        rows=[("#10482","Marina Costa","$ 1,240.00","Paid"),("#10481","Lucas Prado","$ 389.90","Shipped"),("#10480","Ana Duarte","$ 2,015.50","Paid"),("#10479","Rafael Lima","$ 74.00","Pending"),("#10478","Julia Reis","$ 560.00","Shipped")])}[lang]
    im=Image.new("RGB",(W,H),BG); d=ImageDraw.Draw(im)
    d.rectangle((0,0,250,H),fill=(255,255,255)); d.line((250,0,250,H),fill=LINE,width=2)
    d.text((32,34),t["app"],font=F(26,True),fill=BLUE)
    for i,n in enumerate(t["nav"]):
        y=120+i*58
        if i==0: rr(d,(18,y-12,232,y+38),12,(233,240,255))
        d.text((44,y),n,font=F(22,i==0),fill=BLUE if i==0 else MUT)
    d.text((290,36),t["h"],font=F(40,True),fill=INK)
    for i,(a,b,c) in enumerate(t["k"]):
        x=290+i*322
        rr(d,(x,110,x+300,260),18,(255,255,255),LINE)
        d.text((x+24,130),a,font=F(20),fill=MUT); d.text((x+24,168),b,font=F(38,True),fill=INK)
        d.text((x+24,222),c,font=F(20,True),fill=(30,160,90) if c[0]=="+" else (220,70,70))
    rr(d,(290,290,990,640),18,(255,255,255),LINE); d.text((316,310),t["ch"],font=F(24,True),fill=INK)
    vals=[40,55,48,70,62,85,78,95,88,110,100,125]
    for i,v in enumerate(vals):
        x=330+i*54; d.rounded_rectangle((x,600-v*2.2,x+34,600),6,fill=BLUE if i>=9 else (176,198,250))
    rr(d,(1020,290,1560,640),18,(255,255,255),LINE); d.text((1046,310),"Top",font=F(24,True),fill=INK)
    for i,(n,p) in enumerate([("Studio X",82),("Loja Nova" if lang=="pt" else "New Store",64),("Café Sol" if lang=="pt" else "Sun Cafe",47),("Atlas",33)]):
        y=370+i*62; d.text((1046,y),n,font=F(20),fill=INK); rr(d,(1046,y+30,1530,y+40),5,(232,236,244)); rr(d,(1046,y+30,1046+int(484*p/100),y+40),5,BLUE)
    rr(d,(290,670,1560,960),18,(255,255,255),LINE); d.text((316,688),t["tb"],font=F(24,True),fill=INK)
    xs=[316,560,900,1250]
    for x,c in zip(xs,t["cols"]): d.text((x,736),c,font=F(18,True),fill=MUT)
    for r_,row in enumerate(t["rows"]):
        y=772+r_*36; d.line((316,y-4,1534,y-4),fill=LINE)
        for x,c in zip(xs,row): d.text((x,y),c,font=F(20),fill=INK)
    return im

def article(lang):
    pt=dict(h="Guia rápido de reuniões",p=["Antes da reunião, envie a pauta com pelo menos um dia de antecedência.","Defina quem conduz, quem registra e quanto tempo cada tópico merece.","Ao final, registre as decisões e os responsáveis por cada próximo passo.","Compartilhe a ata no mesmo dia, enquanto o contexto ainda está fresco."],f="Tempo médio: 25 minutos")
    en=dict(h="Quick meeting guide",p=["Before the meeting, send the agenda at least one day ahead.","Decide who leads, who takes notes and how long each topic deserves.","At the end, write down the decisions and who owns each next step.","Share the notes the same day, while the context is still fresh."],f="Average time: 25 minutes")
    t=pt if lang=="pt" else en
    im=Image.new("RGB",(W,H),(252,250,246)); d=ImageDraw.Draw(im)
    d.rectangle((0,0,W,90),fill=(255,255,255)); d.line((0,90,W,90),fill=LINE,width=2); d.text((60,26),"Notas · Equipe" if lang=="pt" else "Notes · Team",font=F(28,True),fill=INK)
    d.text((220,200),t["h"],font=F(64,True),fill=INK)
    y=330
    for p in t["p"]:
        d.text((220,y),p,font=F(38),fill=(55,63,80)); y+=96
    rr(d,(220,y+30,760,y+110),16,(233,240,255)); d.text((250,y+50),t["f"],font=F(30,True),fill=BLUE)
    return im

def flyer(lang):
    rows=[l.strip() for l in open("/tmp/store/qr.txt") if l.strip()]
    n=len(rows); cell=14; q=Image.new("RGB",((n+8)*cell,(n+8)*cell),"white"); qd=ImageDraw.Draw(q)
    for y,row in enumerate(rows):
        for x,c in enumerate(row):
            if c=="1": qd.rectangle(((x+4)*cell,(y+4)*cell,(x+5)*cell-1,(y+5)*cell-1),fill=(10,10,10))
    t=dict(pt=("Feira de Tecnologia","Escaneie e veja a programação","Sábado, 14h · Entrada gratuita"),en=("Tech Fair","Scan to see the schedule","Saturday, 2 pm · Free entry"))[lang]
    im=Image.new("RGB",(W,H),(24,34,64)); d=ImageDraw.Draw(im)
    for i in range(0,H,2):
        c=int(24+i*0.03); d.line((0,i,W,i),fill=(c,34+int(i*0.02),64+int(i*0.04)))
    d.text((120,170),t[0],font=F(84,True),fill=(255,255,255))
    d.text((120,310),t[1],font=F(40),fill=(190,205,240)); d.text((120,380),t[2],font=F(36,True),fill=(255,205,90))
    rr(d,(960,200,1480,720),30,(255,255,255)); q=q.resize((440,440),Image.NEAREST); im.paste(q,(1000,240))
    return im
for lang in("pt","en"):
    dashboard(lang).save(f"/tmp/store/bg_dash_{lang}.png"); article(lang).save(f"/tmp/store/bg_text_{lang}.png"); flyer(lang).save(f"/tmp/store/bg_qr_{lang}.png")
print("ok")
