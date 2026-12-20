use tao::dpi::PhysicalPosition;
use tao::event::{Event, WindowEvent};
use tao::event_loop::{ControlFlow, EventLoop};
use tao::window::{Fullscreen, WindowBuilder};
use wry::WebViewBuilder;

/// Abre o totem em tela cheia no monitor pedido (1 = primeira tela, 2 = segunda).
/// No PC de teste a tela 2 já está na vertical.
pub fn abrir(url: &str, tela: u8, tela_cheia: bool) {
    let event_loop = EventLoop::new();
    // Ordena da esquerda para a direita: tela 1 = primeira, tela 2 = segunda (no PC de teste, a vertical).
    let mut monitores: Vec<_> = event_loop.available_monitors().collect();
    monitores.sort_by_key(|m| {
        let p = m.position();
        (p.x, p.y)
    });
    for (i, m) in monitores.iter().enumerate() {
        let pos = m.position();
        let tam = m.size();
        tracing::info!(
            "Monitor {}{}: {}x{} em {},{}",
            i + 1,
            m.name().map(|n| format!(" ({n})")).unwrap_or_default(),
            tam.width,
            tam.height,
            pos.x,
            pos.y
        );
    }
    let indice = (tela.max(1) as usize).saturating_sub(1);
    let monitor = monitores
        .get(indice)
        .cloned()
        .or_else(|| {
            monitores
                .iter()
                .find(|m| m.size().height > m.size().width)
                .cloned()
        })
        .or_else(|| event_loop.primary_monitor());

    let mut builder = WindowBuilder::new()
        .with_title("PDV 2030 Jurunense - Autosserviço")
        .with_decorations(!tela_cheia);

    if let Some(m) = &monitor {
        let pos = m.position();
        let tam = m.size();
        builder = builder
            .with_position(PhysicalPosition::new(pos.x, pos.y))
            .with_inner_size(tam);
        if tela_cheia {
            builder = builder.with_fullscreen(Some(Fullscreen::Borderless(Some(m.clone()))));
        }
        tracing::info!(
            "Totem na tela {} ({}x{} em {},{})",
            tela,
            tam.width,
            tam.height,
            pos.x,
            pos.y
        );
    } else if tela_cheia {
        builder = builder.with_fullscreen(Some(Fullscreen::Borderless(None)));
    }

    let window = builder
        .build(&event_loop)
        .expect("Não foi possível abrir a janela do totem.");
    let _webview = WebViewBuilder::new()
        .with_url(url)
        .build(&window)
        .expect("WebView2 não encontrado. Instale o Microsoft Edge WebView2 Runtime.");

    event_loop.run(move |event, _, control_flow| {
        *control_flow = ControlFlow::Wait;
        if let Event::WindowEvent {
            event: WindowEvent::CloseRequested,
            ..
        } = event
        {
            *control_flow = ControlFlow::Exit;
        }
    });
}
