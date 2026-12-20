"""Mission 01 hangar. A zero price denotes equipment supplied with the aircraft.
The six readings run clockwise from mobility. They're visual estimates, not flight constants.
"""
# ID, full designation, type, credits, standard missiles, radial display, (code, ammo, cost)
FLEET = [
    ('F-16C','F-16C Fighting Falcon','fighter',0,99,(42,52,57,46,45,44),
     [('XMA4',40,0),('UGB',30,3900),('RCL',20,4200)]),
    ('Mirage2000-5','Mirage2000-5','multi',49500,110,(52,65,59,60,44,56),
     [('LASM',15,0),('XMA4',44,6300),('GPB',20,5800),('SFFS',12,8250)]),
    ('A-10A','A-10A Thunderbolt II','attack',55000,200,(26,39,20,94,62,93),
     [('RCL',25,0),('FAEB',25,12500),('XAGM',56,7150)]),
    ('Tornado GR.4','Tornado GR.4','attack',69000,150,(46,64,28,84,69,92),
     [('BDSP',25,0),('LASM',20,6500),('ECMP',20,6400)]),
    ('F/A-18F','F/A-18F Super Hornet','multi',76000,140,(56,66,70,56,68,56),
     [('SAAM',18,0),('SOD',15,8300),('XAGM',32,9200),('ECMP',20,7050)]),
    ('F-2A','F-2A','multi',81000,110,(57,55,62,84,63,60),
     [('LASM',28,0),('QAAM',20,8400),('XMA4',52,8100),('UGB',40,4900)]),
    ('F-14D','F-14D Super Tomcat','fighter',78000,150,(54,86,84,36,62,60),
     [('XLAA',40,0),('SAAM',25,10750),('GPB',30,7800)]),
    ('Su-33','Su-33 Flanker','fighter',85000,160,(73,75,85,40,56,60),
     [('QAAM',25,0),('XMA4',56,10200),('RCL',30,5150)]),
    ('F-15E','F-15E Strike Eagle','multi',91000,180,(52,86,72,78,75,74),
     [('XMA6',60,0),('UGB',60,5600),('SFFS',30,10600),('XAGM',64,11000)]),
    ('Rafale M','Rafale M','multi',90000,160,(76,73,64,83,67,62),
     [('SOD',40,0),('SAAM',35,12500),('XMA6',54,14500),('LASM',40,8500)]),
    ('F-117A','F-117A Nighthawk','attack',105000,130,(36,40,40,91,62,75),
     [('GPB',65,0),('QAAM',15,10700),('LASM',35,10500)]),
    ('Typhoon','Typhoon','fighter',115000,230,(82,88,93,56,68,64),
     [('XLAA',48,0),('XMA6',66,17500),('RCL',32,6200)]),
    ('Su-47','Su-47 Berkut','fighter',126000,270,(92,74,98,60,73,63),
     [('QAAM',40,0),('SAAM',40,12500),('UGB',70,6100)]),
    ('F-22A','F-22A Raptor','fighter',130000,250,(84,93,99,60,83,65),
     [('XMA6',72,0),('QAAM',40,12150),('SOD',55,12250)]),
    ('CFA-44','CFA-44 Nosferatu','fighter',229500,300,(93,84,99,87,52,54),
     [('ADMM',18,0),('EML',24,153000),('ECMP',36,7600)]),
]

# Large stars, small diamonds and crosses in the supplied record, in fleet order.
# These are display marks. They are not level requirements for liveries.
MARKS = [
    (4,9,2), (0,0,0), (9,1,2), (1,1,3), (0,7,4),
    (2,0,9), (0,4,4), (6,8,2), (9,9,2), (0,5,0),
    (0,0,0), (1,8,6), (9,0,2), (3,2,4), (9,9,9),
]

# Attribute flags and display names, indexed by weapon code.
SP = {
    'XMA4': ('10110', '先进中距离空对空导弹|Advanced medium-range air-to-air missile|Усовершенствованная УР средней дальности'),
    'UGB': ('01001', '非制导炸弹|Unguided bomb|Свободнопадающая бомба'),
    'RCL': ('01001', '火箭弹发射器|Rocket launcher|Блок неуправляемых ракет'),
    'LASM': ('01101', '远程空对舰导弹|Long-range air-to-ship missile|Противокорабельная ракета большой дальности'),
    'GPB': ('01100', '精确制导穿透/钻地弹|Guided penetration bomb|Управляемая проникающая бомба'),
    'SFFS': ('01001', '自锻破片子弹药|Self-forging fragments submunitions|Кассетная бомба с поражающими элементами'),
    'FAEB': ('01001', '燃料空气炸弹|Fuel-air explosive bomb|Бомба объёмного взрыва'),
    'XAGM': ('01110', '先进空对地导弹|Advanced air-to-ground missile|Усовершенствованная ракета «воздух – земля»'),
    'BDSP': ('01001', '子母弹药布撒器|Bomblet dispenser|Контейнер с суббоеприпасами'),
    'ECMP': ('00000', '电子干扰吊舱|Electronic countermeasures pod|Контейнер радиоэлектронных помех'),
    'SAAM': ('10100', '半主动制导空对空导弹|Semi-active air-to-air missile|Ракета с полуактивным наведением'),
    'SOD': ('01101', '防区外弹药布撒器|Stand-off dispenser|Управляемый кассетный контейнер'),
    'XLAA': ('10110', '先进远程空对空导弹|Advanced long-range air-to-air missile|Усовершенствованная УР большой дальности'),
    'QAAM': ('10100', '高机动空对空导弹|Quick-manoeuvre air-to-air missile|Высокоманёвренная ракета «воздух – воздух»'),
    'XMA6': ('10110', '先进中距离空对空导弹|Advanced medium-range air-to-air missile|Усовершенствованная УР средней дальности'),
    'ADMM': ('11110', '全方位多用途导弹|All-direction multi-purpose missile|Всеракурсная многоцелевая ракета'),
    'EML': ('11000', '电磁轨道炮|Electromagnetic launcher|Электромагнитная пушка'),
}
