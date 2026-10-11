import Foundation

/// 注入到网页里的脚本。
enum UserScripts {

    /// 弹窗防护：
    /// 1. 把 window.open 直接废掉（这类站点最常见的弹窗/弹下广告就是它）；
    /// 2. 网页里 target="_blank" 的链接改成在当前页面打开，避免点了没反应。
    static let popupGuard = """
    (function () {
        if (window.__javguruPopupGuard) { return; }
        window.__javguruPopupGuard = true;

        try {
            window.open = function () { return null; };
            Object.defineProperty(window, 'open', {
                get: function () { return function () { return null; }; },
                set: function () {},
                configurable: false
            });
        } catch (e) { }

        document.addEventListener('click', function (ev) {
            var el = ev.target;
            while (el && el.tagName !== 'A') { el = el.parentElement; }
            if (!el) { return; }
            var href = el.getAttribute('href') || '';
            if (href.indexOf('http') !== 0) { return; }
            if (el.getAttribute('target') === '_blank' || el.target === '_blank') {
                ev.preventDefault();
                ev.stopPropagation();
                try { window.location.href = href; } catch (e2) { }
            }
        }, true);
    })();
    """
}
