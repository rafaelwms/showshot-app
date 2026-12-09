import 'dart:io';

import 'package:flutter/widgets.dart';

import '../models/app_settings.dart';
import '../models/capture_mode.dart';
import 'app_scope.dart';

/// UI strings. Resolved from [AppLanguage] (system locale by default).
abstract class Strings {
  const Strings();

  static Strings of(BuildContext context) {
    final language = AppScope.of(context).settings.settings.language;
    return forLanguage(language);
  }

  static Strings forLanguage(AppLanguage language) {
    switch (language) {
      case AppLanguage.portuguese:
        return const _Pt();
      case AppLanguage.english:
        return const _En();
      case AppLanguage.system:
        final locale = Platform.localeName.toLowerCase();
        return locale.startsWith('pt') ? const _Pt() : const _En();
    }
  }

  String get appName => 'Show Shot';
  String get tagline;

  // Capture modes
  String modeName(CaptureMode mode);
  String modeDescription(CaptureMode mode);

  // Home
  String get recentCaptures;
  String get noRecentCaptures;
  String get settings;
  String get runsInBackground;
  String get openFolder;
  String get removeFromList;
  String get permissionTitle;
  String get permissionBody;
  String get permissionOpenSettings;
  String get permissionRequest;
  String get quit;
  String get openApp;
  String get trayLeftClick;
  String get trayLeftClickHint;
  String get trayShowMenu;
  String get editorWindow;
  String get editorWindowHint;
  String get editorWindowNormal;
  String get editorWindowMaximized;
  String get editorWindowFullScreen;
  String get rememberTools;
  String get rememberToolsHint;
  String get boldIcons;
  String get boldIconsHint;
  String get hideWindow;

  // Overlay
  String get hintDrag;
  String get hintClickWindow;
  String get hintEnter;
  String get hintEsc;
  String get hintSelectAll;
  String get edit;
  String get copy;
  String get save;
  String get cancel;
  String get capturing;
  String get captureFailed;
  String get extractText;
  String get textCopied;
  String get noTextFound;
  String get readQr;
  String get toolQr;
  String get qrCopied;
  String get noQrFound;
  String get qrLinkTitle;
  String get qrLinkBody;
  String qrManyTitle(int count);
  String get qrManyHint;
  String get qrOpen;
  String get qrOpenFailed;

  // Editor
  String get toolSelect;
  String get toolArrow;
  String get toolLine;
  String get toolRect;
  String get toolEllipse;
  String get toolPen;
  String get toolMarker;
  String get toolText;
  String get toolNumber;
  String get toolBlur;
  String get toolStamp;
  String get toolCrop;
  String get cropFree;
  String get cropOriginal;
  String get cropApply;
  String get cropCancel;
  String get brushSize;
  String get hardness;
  String get stampNoSourceHint;
  String get cropDragHint;
  String get toolHand;
  String get color;
  String get strokeWidth;
  String get smoothing;
  String get smoothingOff;
  String get alignLeft;
  String get alignCenter;
  String get alignRight;
  String get opacity;
  String get fill;
  String get fontSize;
  String get undo;
  String get redo;
  String get zoomIn;
  String get zoomOut;
  String get zoomFit;
  String get zoomActual;
  String get delete;
  String get clearAll;
  String get copyToClipboard;
  String get saveToFile;
  String get saveAs;
  String get discard;
  String get copied;
  String savedTo(String path);
  String savedManyTo(int count, String directory);
  String get saveFailed;
  String get allScreens;
  String get allScreensHint;
  String get allScreensPerScreen;
  String get allScreensCombined;
  String get textPlaceholder;
  String get discardConfirmTitle;
  String get discardConfirmBody;
  String get keepEditing;
  String get editorTitle;

  // Settings
  String get sectionGeneral;
  String get sectionShortcuts;
  String get sectionSaving;
  String get sectionAbout;
  String get launchAtStartup;
  String get launchAtStartupHint;
  String get launchAtStartupBlockedByUser;
  String get launchAtStartupBlockedByPolicy;
  String get openStartupSettings;
  String get showDockIcon;
  String get showDockIconHint;
  String get showTaskbarIcon;
  String get showTaskbarIconHint;
  String get language;
  String get languageSystem;
  String get languagePortuguese;
  String get languageEnglish;
  String get showMagnifier;
  String get showMagnifierHint;
  String get afterCapture;
  String get afterCaptureHint;
  String afterCaptureOption(AfterCaptureAction action);
  String get saveFormat;
  String get jpgQuality;
  String get saveDirectory;
  String get saveDirectoryDefault;
  String get chooseFolder;
  String get askWhereToSave;
  String get askWhereToSaveHint;
  String get saveToLastFolder;
  String get saveToLastFolderHint;
  String get folderAccessMessage;
  String get folderAccessPrompt;
  String get fileNaming;
  String get fileNamingTimestamp;
  String get fileNamingSequence;
  String get namePrefix;
  String get nameSeparator;
  String get separatorSpace;
  String get separatorNone;
  String get nameDigits;
  String get nextFile;
  String get resetCounter;
  String get counterHint;
  String get copyAfterSave;
  String get copyAfterSaveHint;
  String get systemNotifications;
  String get systemNotificationsHint;
  String get resetDefaults;
  String get recordShortcut;
  String get pressKeys;
  String get clearShortcut;
  String get shortcutsHint;
  String get shortcutsHintPortal;
  String get shortcutsChangeInSystem;
  String get shortcutRegisterFailed;
  String get version;
  String get website;
  String get madeBy;
  String get back;
  String get done;
  String get platformNotes;
  String get waylandWarning;
}

class _Pt extends Strings {
  const _Pt();

  @override
  String get tagline => 'Capture. Anote. Compartilhe.';

  @override
  String modeName(CaptureMode mode) => switch (mode) {
    CaptureMode.area => 'Área',
    CaptureMode.window => 'Janela',
    CaptureMode.fullScreen => 'Tela inteira',
    CaptureMode.text => 'Texto',
    CaptureMode.qr => 'QR Code',
    CaptureMode.allScreens => 'Todas as telas',
  };

  @override
  String modeDescription(CaptureMode mode) => switch (mode) {
    CaptureMode.area => 'Arraste para selecionar uma região da tela',
    CaptureMode.window => 'Clique em uma janela para capturá-la',
    CaptureMode.fullScreen => 'Captura o monitor sob o cursor',
    CaptureMode.text => 'Arraste para reconhecer o texto de uma região',
    CaptureMode.qr => 'Arraste sobre um QR Code para lê-lo',
    CaptureMode.allScreens =>
      'Salva todos os monitores de uma vez, sem abrir o editor',
  };

  @override
  String get recentCaptures => 'Capturas recentes';
  @override
  String get noRecentCaptures => 'Suas capturas salvas aparecerão aqui.';
  @override
  String get settings => 'Configurações';
  @override
  String get runsInBackground =>
      'O Show Shot continua ativo na barra de menu. Use os atalhos a qualquer momento.';
  @override
  String get openFolder => 'Mostrar no Finder / pasta';
  @override
  String get removeFromList => 'Remover da lista';
  @override
  String get permissionTitle => Platform.isLinux
      ? 'Permissão para capturar a tela'
      : 'Permissão de gravação de tela';
  @override
  String get permissionBody => Platform.isLinux
      ? 'O sistema pede uma autorização única antes da primeira captura. '
            'Clique em "Permitir capturas" e confirme na janela do sistema.'
      : 'O macOS exige permissão de "Gravação de Tela" para capturar screenshots. '
            'Depois de autorizar em Ajustes do Sistema, reinicie o Show Shot.';
  @override
  String get permissionOpenSettings => 'Abrir Ajustes do Sistema';
  @override
  String get permissionRequest =>
      Platform.isLinux ? 'Permitir capturas' : 'Solicitar permissão';
  @override
  String get quit => 'Sair do Show Shot';
  @override
  String get openApp => 'Abrir Show Shot';
  @override
  String get trayLeftClick => 'Clique esquerdo no ícone';
  @override
  String get trayLeftClickHint =>
      'Ação ao clicar com o botão esquerdo no ícone da barra de menu / bandeja.';
  @override
  String get trayShowMenu => 'Mostrar o menu';
  @override
  String get editorWindow => 'Janela do editor';
  @override
  String get editorWindowHint => 'Como o editor abre depois de uma captura.';
  @override
  String get editorWindowNormal => 'Tamanho da captura';
  @override
  String get editorWindowMaximized => 'Maximizada';
  @override
  String get editorWindowFullScreen => 'Tela cheia';
  @override
  String get rememberTools => 'Lembrar ajustes das ferramentas';
  @override
  String get rememberToolsHint =>
      'Cor, espessura e a última ferramenta usada voltam na próxima captura.';
  @override
  String get boldIcons => 'Ícones em negrito';
  @override
  String get boldIconsHint => 'Traço mais grosso nos ícones do editor.';
  @override
  String get hideWindow => 'Ocultar janela';

  @override
  String get hintDrag => 'Arraste para selecionar uma área';
  @override
  String get hintClickWindow => 'Clique para capturar a janela';
  @override
  String get hintEnter => 'Enter confirma';
  @override
  String get hintSelectAll => 'seleciona a tela inteira';
  @override
  String get hintEsc => 'cancela';
  @override
  String get edit => 'Editar';
  @override
  String get copy => 'Copiar';
  @override
  String get save => 'Salvar';
  @override
  String get cancel => 'Cancelar';
  @override
  String get capturing => 'Capturando…';
  @override
  String get captureFailed => 'Não foi possível capturar a tela.';
  @override
  String get extractText => 'Extrair texto';
  @override
  String get textCopied => 'Texto copiado';
  @override
  String get noTextFound => 'Nenhum texto encontrado';
  @override
  String get readQr => 'Ler QR Code';
  @override
  String get toolQr => 'Ler QR Code';
  @override
  String get qrCopied => 'Conteúdo do QR Code copiado';
  @override
  String get noQrFound => 'Nenhum QR Code encontrado';
  @override
  String get qrLinkTitle => 'QR Code com um link';
  @override
  String get qrLinkBody => 'Este QR Code leva a:';
  @override
  String qrManyTitle(int count) => 'Foram encontrados $count QR Codes';
  @override
  String get qrManyHint =>
      'Escolha o que fazer com cada um. Para ler só um, selecione uma área menor.';
  @override
  String get qrOpen => 'Abrir no navegador';
  @override
  String get qrOpenFailed => 'Não foi possível abrir o link';

  @override
  String get toolSelect => 'Selecionar';
  @override
  String get toolArrow => 'Seta';
  @override
  String get toolLine => 'Linha';
  @override
  String get toolRect => 'Retângulo';
  @override
  String get toolEllipse => 'Elipse';
  @override
  String get toolPen => 'Caneta';
  @override
  String get toolMarker => 'Marcador';
  @override
  String get toolText => 'Texto';
  @override
  String get toolNumber => 'Numeração';
  @override
  String get toolBlur => 'Desfoque';
  @override
  String get toolStamp => 'Carimbo';
  @override
  String get toolCrop => 'Recortar';
  @override
  String get cropFree => 'Livre';
  @override
  String get cropOriginal => 'Original';
  @override
  String get cropApply => 'Aplicar recorte';
  @override
  String get cropCancel => 'Cancelar';
  @override
  String get brushSize => 'Tamanho do pincel';
  @override
  String get hardness => 'Dureza';
  @override
  String get stampNoSourceHint => 'Alt+clique define a origem';
  @override
  String get cropDragHint => 'Arraste para escolher a área';
  @override
  String get toolHand => 'Mover tela';
  @override
  String get color => 'Cor';
  @override
  String get strokeWidth => 'Espessura';
  @override
  String get smoothing => 'Suavizar curvas';
  @override
  String get smoothingOff => 'Desl.';
  @override
  String get alignLeft => 'Alinhar à esquerda';
  @override
  String get alignCenter => 'Centralizar';
  @override
  String get alignRight => 'Alinhar à direita';
  @override
  String get opacity => 'Transparência';
  @override
  String get fill => 'Preenchido';
  @override
  String get fontSize => 'Tamanho do texto';
  @override
  String get undo => 'Desfazer';
  @override
  String get redo => 'Refazer';
  @override
  String get zoomIn => 'Aproximar';
  @override
  String get zoomOut => 'Afastar';
  @override
  String get zoomFit => 'Ajustar à janela';
  @override
  String get zoomActual => 'Tamanho real';
  @override
  String get delete => 'Excluir';
  @override
  String get clearAll => 'Limpar anotações';
  @override
  String get copyToClipboard => 'Copiar';
  @override
  String get saveToFile => 'Salvar';
  @override
  String get saveAs => 'Salvar como…';
  @override
  String get discard => 'Descartar';
  @override
  String get copied => 'Copiado para a área de transferência';
  @override
  String savedTo(String path) => 'Salvo em $path';
  @override
  String savedManyTo(int count, String directory) =>
      '$count telas salvas em $directory';
  @override
  String get saveFailed => 'Não foi possível salvar o arquivo.';
  @override
  String get allScreens => 'Todas as telas';
  @override
  String get allScreensHint =>
      'Atalho/menu "Todas as telas": salva direto na pasta de destino, sem perguntar. Copiar ao salvar só vale para a imagem combinada.';
  @override
  String get allScreensPerScreen => 'Um arquivo por tela';
  @override
  String get allScreensCombined => 'Uma imagem combinada';
  @override
  String get textPlaceholder => 'Digite o texto…';
  @override
  String get discardConfirmTitle => 'Descartar captura?';
  @override
  String get discardConfirmBody => 'As anotações feitas serão perdidas.';
  @override
  String get keepEditing => 'Continuar editando';
  @override
  String get editorTitle => 'Editor';

  @override
  String get sectionGeneral => 'Geral';
  @override
  String get sectionShortcuts => 'Atalhos';
  @override
  String get sectionSaving => 'Salvamento';
  @override
  String get sectionAbout => 'Sobre';
  @override
  String get launchAtStartup => 'Iniciar com o sistema';
  @override
  String get launchAtStartupHint =>
      'Abre o Show Shot silenciosamente ao fazer login.';
  @override
  String get launchAtStartupBlockedByUser =>
      'O Windows bloqueou a inicialização automática porque ela foi '
      'desativada nas Configurações. Ative o Show Shot em Configurações > '
      'Aplicativos > Inicialização.';
  @override
  String get launchAtStartupBlockedByPolicy =>
      'A inicialização automática está bloqueada por uma política da sua '
      'organização.';
  @override
  String get openStartupSettings => 'Abrir Configurações do Windows';
  @override
  String get showDockIcon => 'Mostrar ícone no Dock';
  @override
  String get showDockIconHint =>
      'Por padrão o Show Shot vive apenas na barra de menu.';
  @override
  String get showTaskbarIcon => Platform.isLinux
      ? 'Mostrar ícone no Dock'
      : 'Mostrar ícone na Barra de tarefas';
  @override
  String get showTaskbarIconHint => Platform.isLinux
      ? 'Desligado, o Show Shot vive apenas na barra superior.'
      : 'Desligado, o Show Shot vive apenas na bandeja do sistema.';
  @override
  String get language => 'Idioma';
  @override
  String get languageSystem => 'Automático (sistema)';
  @override
  String get languagePortuguese => 'Português';
  @override
  String get languageEnglish => 'English';
  @override
  String get showMagnifier => 'Lupa de precisão';
  @override
  String get showMagnifierHint =>
      'Mostra uma lupa ao lado do cursor durante a seleção.';
  @override
  String get afterCapture => 'Ao confirmar com Enter';
  @override
  String get afterCaptureHint => 'O que fazer com a área selecionada.';
  @override
  String afterCaptureOption(AfterCaptureAction action) => switch (action) {
    AfterCaptureAction.openEditor => 'Abrir no editor',
    AfterCaptureAction.copyToClipboard => 'Copiar direto',
    AfterCaptureAction.saveToFile => 'Salvar direto',
  };
  @override
  String get saveFormat => 'Formato padrão';
  @override
  String get jpgQuality => 'Qualidade JPG';
  @override
  String get saveDirectory => 'Pasta de destino';
  @override
  String get saveDirectoryDefault => 'Imagens / ShowShot';
  @override
  String get chooseFolder => 'Escolher…';
  @override
  String get askWhereToSave => 'Perguntar onde salvar';
  @override
  String get askWhereToSaveHint =>
      'Desligado: salva direto na pasta de destino.';
  @override
  String get saveToLastFolder => 'Salvar na última pasta usada';
  @override
  String get saveToLastFolderHint =>
      'Se a pasta não existir mais, usa a pasta padrão.';
  @override
  String get folderAccessMessage =>
      'Para salvar direto nesta pasta nas próximas capturas, o Show Shot precisa da sua permissão. Clique em Permitir.';
  @override
  String get folderAccessPrompt => 'Permitir';
  @override
  String get fileNaming => 'Nome dos arquivos';
  @override
  String get fileNamingTimestamp => 'Data e hora';
  @override
  String get fileNamingSequence => 'Sequencial';
  @override
  String get namePrefix => 'Prefixo';
  @override
  String get nameSeparator => 'Separador';
  @override
  String get separatorSpace => 'Espaço';
  @override
  String get separatorNone => 'Nenhum';
  @override
  String get nameDigits => 'Dígitos do contador';
  @override
  String get nextFile => 'Próximo arquivo';
  @override
  String get resetCounter => 'Zerar contador';
  @override
  String get counterHint => 'O contador é global; use Zerar para recomeçar.';
  @override
  String get copyAfterSave => 'Copiar ao salvar';
  @override
  String get copyAfterSaveHint =>
      'Também coloca a imagem na área de transferência.';
  @override
  String get systemNotifications => 'Notificações do sistema';
  @override
  String get systemNotificationsHint =>
      'Avisa quando algo é copiado ou salvo, mesmo com a janela fechada.';
  @override
  String get resetDefaults => 'Restaurar padrões';
  @override
  String get recordShortcut => 'Clique e pressione o atalho';
  @override
  String get pressKeys => 'Pressione as teclas…';
  @override
  String get clearShortcut => 'Remover atalho';
  @override
  String get shortcutsHint =>
      'Os atalhos funcionam globalmente, mesmo com o Show Shot em segundo plano.';
  @override
  String get shortcutsHintPortal =>
      'No Wayland, os atalhos globais são gerenciados pelo sistema: as teclas '
      'escolhidas lá aparecem aqui.';
  @override
  String get shortcutsChangeInSystem => 'Alterar atalhos no sistema';
  @override
  String get shortcutRegisterFailed =>
      'Não foi possível registrar este atalho. Ele pode estar em uso por outro app.';
  @override
  String get version => 'Versão';
  @override
  String get website => 'showshot.rafaelwms.com';
  @override
  String get madeBy => 'Feito com Flutter por Rafael WMS';
  @override
  String get back => 'Voltar';
  @override
  String get done => 'Concluído';
  @override
  String get platformNotes => 'Notas da plataforma';
  @override
  String get waylandWarning =>
      'Sessão Wayland: no modo Janela, a janela é escolhida na ferramenta de captura do sistema.';
}

class _En extends Strings {
  const _En();

  @override
  String get tagline => 'Capture. Annotate. Share.';

  @override
  String modeName(CaptureMode mode) => switch (mode) {
    CaptureMode.area => 'Area',
    CaptureMode.window => 'Window',
    CaptureMode.fullScreen => 'Full screen',
    CaptureMode.text => 'Text',
    CaptureMode.qr => 'QR code',
    CaptureMode.allScreens => 'All screens',
  };

  @override
  String modeDescription(CaptureMode mode) => switch (mode) {
    CaptureMode.area => 'Drag to select a region of the screen',
    CaptureMode.window => 'Click a window to capture it',
    CaptureMode.text => 'Drag to recognize text in a region',
    CaptureMode.qr => 'Drag over a QR code to read it',
    CaptureMode.fullScreen => 'Captures the display under the cursor',
    CaptureMode.allScreens =>
      'Saves every display at once, without opening the editor',
  };

  @override
  String get recentCaptures => 'Recent captures';
  @override
  String get noRecentCaptures => 'Your saved captures will show up here.';
  @override
  String get settings => 'Settings';
  @override
  String get runsInBackground =>
      'Show Shot keeps running in the menu bar / tray. Use the shortcuts any time.';
  @override
  String get openFolder => 'Reveal in folder';
  @override
  String get removeFromList => 'Remove from list';
  @override
  String get permissionTitle => Platform.isLinux
      ? 'Screen capture permission'
      : 'Screen recording permission';
  @override
  String get permissionBody => Platform.isLinux
      ? 'Your system asks for a one-time authorization before the first '
            'capture. Click "Allow captures" and confirm in the system dialog.'
      : 'macOS requires the "Screen Recording" permission to take screenshots. '
            'After granting it in System Settings, restart Show Shot.';
  @override
  String get permissionOpenSettings => 'Open System Settings';
  @override
  String get permissionRequest =>
      Platform.isLinux ? 'Allow captures' : 'Request permission';
  @override
  String get quit => 'Quit Show Shot';
  @override
  String get openApp => 'Open Show Shot';
  @override
  String get trayLeftClick => 'Left click on the icon';
  @override
  String get trayLeftClickHint =>
      'What a left click on the menu bar / tray icon does.';
  @override
  String get trayShowMenu => 'Show the menu';
  @override
  String get editorWindow => 'Editor window';
  @override
  String get editorWindowHint => 'How the editor opens after a capture.';
  @override
  String get editorWindowNormal => 'Capture size';
  @override
  String get editorWindowMaximized => 'Maximized';
  @override
  String get editorWindowFullScreen => 'Full screen';
  @override
  String get rememberTools => 'Remember tool settings';
  @override
  String get rememberToolsHint =>
      'Color, width and the last tool used come back on the next capture.';
  @override
  String get boldIcons => 'Bold icons';
  @override
  String get boldIconsHint => 'Thicker strokes for the editor icons.';
  @override
  String get hideWindow => 'Hide window';

  @override
  String get hintDrag => 'Drag to select an area';
  @override
  String get hintClickWindow => 'Click to capture the window';
  @override
  String get hintEnter => 'Enter confirms';
  @override
  String get hintSelectAll => 'selects the whole screen';
  @override
  String get hintEsc => 'cancels';
  @override
  String get edit => 'Edit';
  @override
  String get copy => 'Copy';
  @override
  String get save => 'Save';
  @override
  String get cancel => 'Cancel';
  @override
  String get capturing => 'Capturing…';
  @override
  String get captureFailed => 'Could not capture the screen.';
  @override
  String get extractText => 'Extract text';
  @override
  String get textCopied => 'Text copied';
  @override
  String get noTextFound => 'No text found';
  @override
  String get readQr => 'Read QR code';
  @override
  String get toolQr => 'Read QR code';
  @override
  String get qrCopied => 'QR code content copied';
  @override
  String get noQrFound => 'No QR code found';
  @override
  String get qrLinkTitle => 'QR code with a link';
  @override
  String get qrLinkBody => 'This QR code points to:';
  @override
  String qrManyTitle(int count) => '$count QR codes found';
  @override
  String get qrManyHint =>
      'Choose what to do with each one. To read just one, select a smaller area.';
  @override
  String get qrOpen => 'Open in browser';
  @override
  String get qrOpenFailed => 'Could not open the link';

  @override
  String get toolSelect => 'Select';
  @override
  String get toolArrow => 'Arrow';
  @override
  String get toolLine => 'Line';
  @override
  String get toolRect => 'Rectangle';
  @override
  String get toolEllipse => 'Ellipse';
  @override
  String get toolPen => 'Pen';
  @override
  String get toolMarker => 'Highlighter';
  @override
  String get toolText => 'Text';
  @override
  String get toolNumber => 'Numbered step';
  @override
  String get toolBlur => 'Blur';
  @override
  String get toolStamp => 'Clone stamp';
  @override
  String get toolCrop => 'Crop';
  @override
  String get cropFree => 'Free';
  @override
  String get cropOriginal => 'Original';
  @override
  String get cropApply => 'Apply crop';
  @override
  String get cropCancel => 'Cancel';
  @override
  String get brushSize => 'Brush size';
  @override
  String get hardness => 'Hardness';
  @override
  String get stampNoSourceHint => 'Alt+click sets the source';
  @override
  String get cropDragHint => 'Drag to choose the area';
  @override
  String get toolHand => 'Pan';
  @override
  String get color => 'Color';
  @override
  String get strokeWidth => 'Stroke width';
  @override
  String get smoothing => 'Smooth curves';
  @override
  String get smoothingOff => 'Off';
  @override
  String get alignLeft => 'Align left';
  @override
  String get alignCenter => 'Align center';
  @override
  String get alignRight => 'Align right';
  @override
  String get opacity => 'Opacity';
  @override
  String get fill => 'Filled';
  @override
  String get fontSize => 'Font size';
  @override
  String get undo => 'Undo';
  @override
  String get redo => 'Redo';
  @override
  String get zoomIn => 'Zoom in';
  @override
  String get zoomOut => 'Zoom out';
  @override
  String get zoomFit => 'Fit to window';
  @override
  String get zoomActual => 'Actual size';
  @override
  String get delete => 'Delete';
  @override
  String get clearAll => 'Clear annotations';
  @override
  String get copyToClipboard => 'Copy';
  @override
  String get saveToFile => 'Save';
  @override
  String get saveAs => 'Save as…';
  @override
  String get discard => 'Discard';
  @override
  String get copied => 'Copied to clipboard';
  @override
  String savedTo(String path) => 'Saved to $path';
  @override
  String savedManyTo(int count, String directory) =>
      '$count screens saved to $directory';
  @override
  String get saveFailed => 'Could not save the file.';
  @override
  String get allScreens => 'All screens';
  @override
  String get allScreensHint =>
      'The "All screens" shortcut/menu saves straight to the destination folder, without asking. Copy when saving only applies to the combined image.';
  @override
  String get allScreensPerScreen => 'One file per screen';
  @override
  String get allScreensCombined => 'One combined image';
  @override
  String get textPlaceholder => 'Type your text…';
  @override
  String get discardConfirmTitle => 'Discard capture?';
  @override
  String get discardConfirmBody => 'Your annotations will be lost.';
  @override
  String get keepEditing => 'Keep editing';
  @override
  String get editorTitle => 'Editor';

  @override
  String get sectionGeneral => 'General';
  @override
  String get sectionShortcuts => 'Shortcuts';
  @override
  String get sectionSaving => 'Saving';
  @override
  String get sectionAbout => 'About';
  @override
  String get launchAtStartup => 'Launch at login';
  @override
  String get launchAtStartupHint =>
      'Starts Show Shot silently when you sign in.';
  @override
  String get launchAtStartupBlockedByUser =>
      'Windows blocked launch at startup because it was turned off in '
      'Settings. Turn Show Shot on in Settings > Apps > Startup.';
  @override
  String get launchAtStartupBlockedByPolicy =>
      'Launch at startup is blocked by your organization\'s policy.';
  @override
  String get openStartupSettings => 'Open Windows Settings';
  @override
  String get showDockIcon => 'Show Dock icon';
  @override
  String get showDockIconHint =>
      'By default Show Shot lives only in the menu bar.';
  @override
  String get showTaskbarIcon =>
      Platform.isLinux ? 'Show Dock icon' : 'Show taskbar icon';
  @override
  String get showTaskbarIconHint => Platform.isLinux
      ? 'When off, Show Shot lives only in the top bar.'
      : 'When off, Show Shot lives only in the system tray.';
  @override
  String get language => 'Language';
  @override
  String get languageSystem => 'Automatic (system)';
  @override
  String get languagePortuguese => 'Português';
  @override
  String get languageEnglish => 'English';
  @override
  String get showMagnifier => 'Precision magnifier';
  @override
  String get showMagnifierHint =>
      'Shows a loupe next to the cursor while selecting.';
  @override
  String get afterCapture => 'When confirming with Enter';
  @override
  String get afterCaptureHint => 'What to do with the selected area.';
  @override
  String afterCaptureOption(AfterCaptureAction action) => switch (action) {
    AfterCaptureAction.openEditor => 'Open in editor',
    AfterCaptureAction.copyToClipboard => 'Copy right away',
    AfterCaptureAction.saveToFile => 'Save right away',
  };
  @override
  String get saveFormat => 'Default format';
  @override
  String get jpgQuality => 'JPG quality';
  @override
  String get saveDirectory => 'Destination folder';
  @override
  String get saveDirectoryDefault => 'Pictures / ShowShot';
  @override
  String get chooseFolder => 'Choose…';
  @override
  String get askWhereToSave => 'Ask where to save';
  @override
  String get askWhereToSaveHint =>
      'Off: saves straight into the destination folder.';
  @override
  String get saveToLastFolder => 'Save to the last used folder';
  @override
  String get saveToLastFolderHint =>
      'If the folder no longer exists, uses the default folder.';
  @override
  String get folderAccessMessage =>
      'To save straight into this folder on future captures, Show Shot needs your permission. Click Allow.';
  @override
  String get folderAccessPrompt => 'Allow';
  @override
  String get fileNaming => 'File names';
  @override
  String get fileNamingTimestamp => 'Date and time';
  @override
  String get fileNamingSequence => 'Sequential';
  @override
  String get namePrefix => 'Prefix';
  @override
  String get nameSeparator => 'Separator';
  @override
  String get separatorSpace => 'Space';
  @override
  String get separatorNone => 'None';
  @override
  String get nameDigits => 'Counter digits';
  @override
  String get nextFile => 'Next file';
  @override
  String get resetCounter => 'Reset counter';
  @override
  String get counterHint => 'The counter is global; use Reset to start over.';
  @override
  String get copyAfterSave => 'Copy when saving';
  @override
  String get copyAfterSaveHint => 'Also puts the image on the clipboard.';
  @override
  String get systemNotifications => 'System notifications';
  @override
  String get systemNotificationsHint =>
      'Tells you when something is copied or saved, even with the window closed.';
  @override
  String get resetDefaults => 'Reset to defaults';
  @override
  String get recordShortcut => 'Click and press the shortcut';
  @override
  String get pressKeys => 'Press keys…';
  @override
  String get clearShortcut => 'Remove shortcut';
  @override
  String get shortcutsHint =>
      'Shortcuts work globally, even while Show Shot is in the background.';
  @override
  String get shortcutsHintPortal =>
      'On Wayland, global shortcuts are managed by the system: the keys '
      'chosen there show up here.';
  @override
  String get shortcutsChangeInSystem => 'Change shortcuts in the system';
  @override
  String get shortcutRegisterFailed =>
      'This shortcut could not be registered. Another app may already use it.';
  @override
  String get version => 'Version';
  @override
  String get website => 'showshot.rafaelwms.com';
  @override
  String get madeBy => 'Built with Flutter by Rafael WMS';
  @override
  String get back => 'Back';
  @override
  String get done => 'Done';
  @override
  String get platformNotes => 'Platform notes';
  @override
  String get waylandWarning =>
      "Wayland session: in Window mode, you pick the window in the system's screenshot tool.";
}
