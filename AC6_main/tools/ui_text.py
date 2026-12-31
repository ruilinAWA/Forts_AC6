"""Shared layout order for zh, en and ru. A pipe separates localized strings."""
pages={
'main':('主菜单|Main menu|Главное меню',[
('战役|Campaign|Кампания','随着故事线来玩游戏。|Play through the campaign.|Пройдите сюжетную кампанию.'),
('在线|Online|Сетевая игра','在 Forts 多人房间中协同出击。|Fly together in a Forts multiplayer lobby.|Совместный вылет в сетевой игре Forts.'),
('选项|Options|Настройки','调整操作、字幕、语言、显示和声音。|Set controls, subtitles, language, graphics and sound.|Управление, субтитры, язык, графика и звук.'),
('游戏数据|Game data|Данные игры','查看本局飞行记录和最高得分。|View this session’s records and high score.|Журнал полётов и лучший результат этой игры.')]),
'campaign':('战役|Campaign|Кампания',[
('继续先前的战役|Resume campaign|Продолжить кампанию','从上次中断的位置继续战役。|Continue the campaign where you left off.|Продолжите кампанию с места остановки.'),
('新游戏|New game|Новая игра','确认难度后将清空战役进度、金钱、机库和画廊记录。|Confirming difficulty clears campaign progress, credits, hangar items and gallery records.|После выбора сложности прогресс, деньги, ангар и записи галереи будут сброшены.'),
('自由关卡|Free mission|Выбор задания','选择关卡和难度。|Select a mission and difficulty.|Выберите задание и сложность.'),
('教学模式|Tutorial|Обучение','查看当前操作，在无敌军的空域训练。|Check your controls and practise without enemies.|Посмотрите управление и потренируйтесь без противников.'),
('画廊|Gallery|Галерея','查看战果和各关战斗统计，或播放音乐。|View results, mission records and music.|Итоги, статистика заданий и музыка.'),
('继承存档开始新游戏|New game with saved data|Новая игра с переносом','从任务 01 重新开始，保留金钱、机库、解锁内容和全部记录。|Start at Mission 01 with all credits, equipment, unlocks and records.|Начните с задания 01, сохранив деньги, технику, доступ к покупкам и все записи.'),
('继续自由任务|Resume free mission|Продолжить вылет','继续上次中断的自由任务。|Resume the suspended free mission.|Продолжите прерванный свободный вылет.')]),
'difficulty':('任务难度|Difficulty|Сложность',[
('简单|Easy|Легко','无限机炮，导弹伤害 24%，无失速，减速下限 220，触地反弹并受损 5%。|Unlimited gun, 24% missile damage, no stalls. Braking stops at 220. Ground bounce costs 5%.|Пушка без лимита, урон ракет 24%, без сваливания. Торможение до 220. Отскок от земли наносит 5% урона.'),
('普通|Normal|Обычно','无限机炮，导弹伤害 24%。|Unlimited gun and 24% damage per missile hit.|Пушка без лимита. Урон от попадания ракеты 24%.'),
('困难|Hard|Сложно','机炮 800 发，导弹伤害 46%。|800 gun rounds and 46% damage per missile hit.|800 снарядов. Урон от попадания ракеты 46%.'),
('专家|Expert|Эксперт','携带 90% 弹药，导弹伤害 82%。|90% ammunition and 82% damage per missile hit.|Боезапас 90%. Урон от попадания ракеты 82%.'),
('王牌|Ace|Ас','携带 75% 弹药，装填时间增加 25%，导弹命中即击毁。|75% ammunition, 25% longer reloads. One missile hit is fatal.|Боезапас 75%. Перезарядка дольше на 25%. Одна ракета сбивает самолёт.'),
('自由飞行模式|Free flight|Свободный полёт','在没有敌军的 Gracemeria 自由飞行。|Explore Gracemeria without enemies.|Свободный полёт над Грейсмерией без противников.')]),
'prep':('任务准备|Mission preparation|Подготовка к заданию',[
('开始任务|Start mission|Начать задание','选择战机并出击。|Select an aircraft and launch.|Выберите самолёт и начните вылет.'),
('格纳库|Hangar|Ангар','购买或出售飞机和特殊武器。|Buy or sell aircraft and special weapons.|Покупайте и продавайте самолёты и специальное вооружение.'),
('简报|Briefing|Инструктаж','查看作战区域和敌军部署。|Review the area and enemy positions.|Изучите район операции и позиции противника.'),
('教学模式|Tutorial|Обучение','查看操作说明，进入训练飞行。|Review the controls and start training.|Изучить управление и начать тренировку.'),
('画廊|Gallery|Галерея','查看战果和各关战斗统计，或播放音乐。|View results, mission records and music.|Итоги, статистика заданий и музыка.'),
('设定|Options|Настройки','调整飞行和界面设置。|Change flight and interface settings.|Изменить настройки полёта и интерфейса.'),
('退出任务|Leave mission|Выйти из задания','返回战役菜单。|Return to the campaign menu.|Вернуться в меню кампании.')]),
'gallery':('画廊|Gallery|Галерея',[
('勋章|Medals|Медали','查看击坠里程碑。|View your aerial victories.|Посмотреть награды за воздушные победы.'),
('击杀记录|Kill record|Сбитые цели','查看本局击坠记录。|View confirmed kills this session.|Сбитые цели за эту игру.'),
('战果|Results|Результаты','查看累计飞行时间、出击次数和击杀记录。|View total flight time, sorties and kills.|Общее время полётов, вылеты и уничтоженные цели.'),
('战斗统计|Combat statistics|Статистика боя','按任务查看通关评级、得分和击杀率。|Review ranks, scores and kill ratios by mission.|Ранги, очки и доля побед по заданиям.'),
('查看回放|Replays|Повторы','此版本未启用回放。|Replays are unavailable in this version.|В этой версии повторы недоступны.'),
('查看剧情动画|Cutscenes|Сюжетные ролики','尚未安装剧情影片。|No cutscenes installed.|Сюжетные ролики не установлены.'),
('播放音乐|Music player|Музыкальный проигрыватель','选择并播放音乐。|Select and play a track.|Выберите композицию для воспроизведения.')]),
'options':('选项|Options|Настройки',[
('控制器设置|Controller settings|Управление','调整俯仰、自由视角和滚转／偏航。|Adjust pitch, free look, roll and yaw.|Настройте тангаж, обзор, крен и рыскание.'),
('字幕设置|Subtitles|Субтитры','为后续剧情设置字幕，语音为英语。|Set subtitles for future story scenes. Voices are in English.|Субтитры будущих роликов. Озвучка на английском.'),
('语言设置|Language|Язык','更改菜单、格纳库和选关界面语言。|Change the language of menus, hangar and mission selection.|Язык меню, ангара и выбора заданий.'),
('显示设置|Display|Графика','设置近距离桥梁和场景细节。|Choose bridge and scenery detail.|Детализация моста и окружающего мира.'),
('声音设置|Sound|Звук','单独调整音乐与音效，或使用游戏音量。|Set music and effects separately or use game levels.|Настройте музыку и эффекты отдельно или используйте громкость игры.')]),
'controller':('控制器设置|Controller settings|Управление',[
('俯仰控制|Pitch|Тангаж','反向时交换 W 和 S。|Reverse to swap W and S.|Инверсия меняет местами W и S.'),
('视角控制|Free look|Свободный обзор','反向时，按住 C 的鼠标水平和垂直方向同时反转。|Reverse both mouse axes while holding C.|Инверсия обеих осей мыши при удержании C.'),
('滚转/偏航|Roll / yaw|Крен / рыскание','反向时交换 Q 和 A、E 和 D。|Reverse to swap Q with A and E with D.|Инверсия меняет местами Q и A, E и D.')]),
'language':('语言设置|Language|Язык',[
('自动|Automatic|Автоматически','跟随 Forts 界面语言。|Use the Forts language.|Использовать язык Forts.'),
('中文|Chinese|Китайский','使用中文菜单。|Show menus in Chinese.|Китайский интерфейс.'),
('英语|English|Английский','使用英语菜单。|Show menus in English.|Английский интерфейс.'),
('俄语|Russian|Русский','使用俄语菜单。|Show menus in Russian.|Русский интерфейс.')]),
'display':('显示设置|Display|Графика',[
('建筑性能|Building detail|Детализация зданий','标准模式简化近景桥梁装饰。更高模式保留更多细节。|Standard simplifies nearby bridge details. Higher draws more detail.|Стандартный режим упрощает мост вблизи. Повышенный сохраняет больше деталей.'),
('座舱仪表|Cockpit instruments|Приборы кабины','9700X实测，动态模式下1000fps会掉到700fps|On a 9700X, dynamic instruments reduced frame rate from 1000 to 700 FPS.|На 9700X частота кадров с динамическими приборами снизилась с 1000 до 700 FPS.')]),
'loadout':('初始武器|Starting weapon|Начальное оружие',[
('MSSL|MSSL|MSSL','普通导弹。飞行中按 Tab 切换武器。|Standard missile. Use Tab to switch weapons in flight.|Стандартная ракета. Смена оружия в полёте — Tab.'),
('XMA4|XMA4|XMA4','可锁定四个空中目标。|Air-to-air missile with up to four targets.|Ракета «воздух — воздух» с захватом до четырёх целей.')])
}
pages['subtitles']=('字幕设置|Subtitles|Субтитры',[(name,'英语语音。此设置保留给后续剧情。|English voices. This preference applies to future cutscenes.|Английская озвучка. Настройка для будущих роликов.') for name in [
'英语语音/自动字幕|English / Auto subtitles|Англ. речь / Авто',
'英语语音/中文字幕|English / Chinese subtitles|Англ. речь / Китайские субтитры',
'英语语音/英语字幕|English / English subtitles|Англ. речь / Английские субтитры',
'英语语音/俄语字幕|English / Russian subtitles|Англ. речь / Русские субтитры',
'英语语音/无字幕|English / No subtitles|Англ. речь / Без субтитров']])
mode='按确认键切换独立音量或跟随游戏。|Confirm to switch between independent and game volume.|Подтвердите для переключения между своей громкостью и громкостью игры.'
vol='A 减小，D 增大。按住连续调整。|A lowers the volume, D raises it. Hold to repeat.|A — тише, D — громче. Удерживайте для быстрой регулировки.'
pages['audio']=('声音设置|Sound|Звук',[
('背景音乐|Background music|Фоновая музыка',mode),('背景音乐音量|Music volume|Громкость музыки',vol),
('音效|Sound effects|Звуковые эффекты',mode),('音效音量|Effects volume|Громкость эффектов',vol),
('原版背景音乐|Forts music|Музыка Forts','启用或屏蔽 Forts 原版背景音乐，不影响 AC6 音乐和音效。|Enable or mute the Forts soundtrack without changing AC6 music or effects.|Включить или отключить музыку Forts, не меняя музыку и звуки AC6.')])
missions=[
'Gracemeria (首都) 侵攻作战|Invasion of Gracemeria|Вторжение в Грейсмерию',
'Vitoze 防空战|Vitoze Aerial Defense|Оборона Витозе',
'Sipli 平原战|Sipli Field|Равнина Сипли',
'Bartolomeo 要塞攻略战|Bartolomeo Fortress|Крепость Бартоломео',
'Anea 登陆战|Anea Landing|Высадка в Анее',
'Silvat 解围战|Siege on Silvat|Осада Сильвата',
'Selumna 峰空战|Selumna Peak|Пик Селумна',
'San Loma 突袭战|San Loma Assault|Штурм Сан-Ломы',
'重型管制巡航机|Heavy Command Cruiser|Тяжёлый командный крейсер',
'Ragno 要塞攻略战|Ragno Fortress|Крепость Раньо',
'Moloch 沙漠攻略战|The Moloch Desert|Пустыня Молох',
'大规模杀伤性武器|Weapons of Mass Destruction|Оружие массового поражения',
'Gracemeria (首都) 解放作战|Liberation of Gracemeria|Освобождение Грейсмерии',
'Gracemeria 防空战|Gracemeria Patrol|Патруль над Грейсмерией',
'“大吊灯”攻略作战|Chandelier|Операция «Люстра»']
