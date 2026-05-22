// 获取版本号
function getVersion() {
    $.ajax({
        type: "GET",
        url: 'api/picsive/get/outdated/',
        success: function (rep) {
            rep = jQuery.parseJSON(JSON.stringify(rep));
            if (rep.code) {
                biuInfo.pPximgRProxyURL = rep.msg.online.pPximgRProxyURL;
                let currentVer = rep.msg.current;
                if (!rep.msg.latest)
                    currentVer += " (有新版本啦)";
                $('#hint-current-verson').html(currentVer);
            }
        },
        error: function (e) {
            console.log(e);
        }
    });
}

// 检测更新
function checkOutdated() {
    $('#btnCheckUP').tooltipster('content', '检测中...');
    $.ajax({
        type: "GET",
        url: 'api/picsive/get/outdated/',
        success: function (rep) {
            rep = jQuery.parseJSON(JSON.stringify(rep));
            if (rep.code) {
                if (rep.msg.latest) {
                    $('#btnCheckUP').tooltipster('content', '哇哦，这就是最新版本哦');
                } else {
                    $('#btnCheckUP').attr('onclick', 'javascript: window.open("https://biu.tls.moe/", "_blank")');
                    $('#btnCheckUP').html("可以更新啦");
                    $('#btnCheckUP').tooltipster('content', '有新版本了，点击进入官网下载');
                }
            }
        },
        error: function (e) {
            console.log(e);
        }
    });
}

// 结果 HTML 内容加载
function btnGetHTML(type) {
    if (type === 'none') {
        return '<article class="thumb"><a href="./" class="imageBtn"><img src="static/multiverse/images/tea.jpg" alt="无"" /></a><h2>什么都没有找到...</h2><p>这里什么都没有哦~</p></article>';
    }
}

// 获取 get 内容
function getGetArg(variable) {
    var query = window.location.search.substring(1);
    var vars = query.split("&");
    for (var i = 0; i < vars.length; i++) {
        var pair = vars[i].split("=");
        if (pair[0] == variable) { return pair[1]; }
    }
    return false;
}

// 修改搜索框内容
function changeSrhBox(c, is = 1) {
    if (c !== '') {
        $('#srhBox').val(c);
        srhBoxStu();
    }
    if (is > 0) {
        $('.poptrox-popup').trigger('poptrox_close');
        $(window).scrollTop(0);
        $('#srhBox').focus();
        if (is > 1 && $('#srhBox').val() !== '') {
            srhBoxDo();
        }
    }
}

// tooltip 初始化
function loadTooltip(c = '.tooltip') {
    $(c).tooltipster({
        debug: false,
        trigger: 'custom',
        triggerOpen: {
            mouseenter: true,
            click: true,
            touchstart: true,
            tap: true
        },
        triggerClose: {
            mouseleave: true,
            scroll: true,
            touchleave: true,
            tap: true
        },
        theme: 'tooltipster-noir',
        animation: 'fade',
        animationDuration: 250,
        arrow: false,
        delay: 200,
    });
}

// 搜索设置显示动画
// function isShowSettings() {
//     if ($('#settings').css('display') === 'none') {
//         $('#main').addClass('aniMoveDown');
//         $('#settings').css('z-index', '999');
//         $('#settings').delay(300).fadeIn();
//     } else {
//         $('#settings').fadeOut(300);
//         $('#settings').css('z-index', '-999');
//         $('#main').removeClass('aniMoveDown');
//     }
// }

// 搜索动画
function cssShowLoading() {
    $('#settings').fadeOut(200);
    $('#settings').css('z-index', '-999');
    $('#main').removeClass('aniMoveDown');
    $('body').addClass('is-preload');
}

// 正则匹配
function regMatch(regex, str) {
    r = []
    while ((m = regex.exec(str)) !== null) {
        if (m.index === regex.lastIndex) {
            regex.lastIndex++;
        }
        m.forEach((match, groupIndex) => {
            r[groupIndex] = match;
        });
    }
    return r;
}

// 下载全部图片
function dlPageAll() {
    if (confirm("你确定要一下子下载全部的图片嘛？！还是原图哎...\n其实点击图片右上角也可以下载。"))
        $('.thumbAction').each(function () {
            if ($(this).children('a:last')[0]['target'] !== '_blank') {
                $(this).children('a:last')[0].click();
            }
        });
}

function _sleep(ms) {
    return new Promise(resolve => setTimeout(resolve, ms));
}

async function dlMarksAll() {
    if (!tmpPageData || !tmpPageData.args || !tmpPageData.args.ops || tmpPageData.args.ops.method !== 'userMarks')
        return;
    const restrict = (tmpPageData.args.fun && tmpPageData.args.fun.restrict) ? tmpPageData.args.fun.restrict : 'public';
    const user = (tmpPageData.args.fun && tmpPageData.args.fun.userID) ? tmpPageData.args.fun.userID : '';
    if (!confirm(`确定要下载“收藏@${restrict}”的所有图片吗？\n将会逐页拉取并加入下载队列。`))
        return;
    let next = '0';
    let queued = 0;
    while (true) {
        let rep = null;
        try {
            rep = await $.ajax({
                type: "GET",
                url: "api/picsive/get/idmarks/",
                data: {
                    userID: user,
                    restrict: restrict,
                    totalPage: '1',
                    groupIndex: next,
                    tmp: '0@0',
                }
            });
        } catch (e) {
            alert("拉取收藏失败");
            return;
        }
        rep = jQuery.parseJSON(JSON.stringify(rep));
        if (!rep.code)
            break;
        const data = (rep.msg && rep.msg.rst && rep.msg.rst.data) ? rep.msg.rst.data : [];
        for (let i = 0; i < data.length; i++) {
            const workID = String(data[i].id || "");
            if (!workID)
                continue;
            let payload = "none";
            if (data[i].all) {
                const temp = data[i].all;
                payload = JSON.stringify({
                    id: temp.id,
                    type: temp.type,
                    title: temp.title,
                    create_date: temp.create_date,
                    user: temp.user,
                    meta_single_page: temp.meta_single_page,
                    meta_pages: temp.meta_pages
                });
            }
            $.ajax({
                type: "POST",
                async: true,
                url: "api/picsive/do/dl/",
                data: {
                    kt: `收藏@${restrict}`,
                    workID: workID,
                    data: payload
                }
            });
            queued++;
            if (queued % 20 === 0)
                await _sleep(200);
            else
                await _sleep(80);
        }
        next = String(rep.msg.args.ops.markNex || "None");
        if (next === "None" || next === "")
            break;
    }
    alert(`已加入下载队列：${queued}`);
}

// 切换面板
function togglePanel(id) {
    function toggleClassActive(_, className = "active") {
        if (_) {
            if (_.attr("class") && _.attr("class").includes(className))
                _.removeClass(className);
            else
                _.addClass(className);
        }
    }
    toggleClassActive($(id));
    // toggleClassActive($("body"), "content-active");
}

// 分割并排除空白项
function splitNoEmpty(c, symbol) {
    let r = [];
    const li = c.replace(" ", "").split(symbol);
    for (let i = 0; i < li.length; i++) {
        if (li[i])
            r.push(li[i])
    }
    return r;
}

// encodeURIComponent with [",']
function maybeEncode(c) {
    return encodeURIComponent(c).replaceAll("\"", "%22").replaceAll("'", "%27");
}

// XSS Prevention
function maybeXSS(c) {
    CHARS = { "<": "&lt;", "\"": "&quot;", "'": "&_quot;", "&": "&amp;" };
    const KEYS = Object.keys(CHARS);
    for (let i = 0; i < KEYS.length; i++) {
        const key = KEYS[i];
        c = c.replaceAll(key, CHARS[key]);
    }
    return c;
}

// Title Name
function changeTitleName(name, from = null) {
    if (from === null) from = "Picsive";
    name = name.replace(/[a-z]/, fl => fl.toUpperCase());
    const final = from ? `${name} - ${from}` : name;
    const _title = $("title");
    if (_title) _title.html(final); else return false;
    return true;
}

var setupSessionId = null;

function setupRefreshState() {
    $.ajax({
        type: "GET",
        url: "api/picsive/sys/state/",
        success: function (rep) {
            rep = jQuery.parseJSON(JSON.stringify(rep));
            if (!rep.code) return;
            const s = rep.msg;
            const ready = s.ready ? "已登录" : "未登录";
            const user = s.user_id ? `，用户ID: ${s.user_id}` : "";
            const proxy = s.proxy ? `，代理: ${s.proxy}` : "";
            const err = s.error ? `，错误: ${s.error}` : "";
            $("#setupStateText").html(`${ready}${user}${proxy}${err}`);
            if (!s.ready) {
                $("#setupHint").css("display", "block");
                $("#setupHint").html("未登录：请打开设置完成首次登录");
            } else {
                $("#setupHint").css("display", "none");
                $("#setupHint").html("");
            }
        },
        error: function () { }
    });
}

function setupCheckNetwork() {
    const el = $("#btnSetupCheckNet");
    el.tooltipster("content", "检测中...");
    $.ajax({
        type: "GET",
        url: "api/picsive/sys/setup/network_check/",
        data: { proxy: "auto" },
        success: function (rep) {
            rep = jQuery.parseJSON(JSON.stringify(rep));
            if (!rep.code) throw Error();
            if (rep.msg.ok) {
                const p = rep.msg.used_proxy ? `代理: ${rep.msg.used_proxy}` : "直连";
                el.tooltipster("content", `可访问 Pixiv.net (${p})`);
            } else {
                el.tooltipster("content", `无法访问 Pixiv.net（系统代理: ${rep.msg.system_proxy || "无"}）`);
            }
        },
        error: function () {
            el.tooltipster("content", "检测失败");
        }
    });
}

function setupBeginLogin() {
    const el = $("#btnSetupBeginLogin");
    el.tooltipster("content", "准备中...");
    $.ajax({
        type: "GET",
        url: "api/picsive/sys/setup/login_begin/",
        success: function (rep) {
            rep = jQuery.parseJSON(JSON.stringify(rep));
            if (!rep.code) throw Error();
            setupSessionId = rep.msg.session_id;
            if (rep.msg.login_url) window.open(rep.msg.login_url, "_blank");
            el.tooltipster("content", "已打开登录页面，请完成登录后粘贴 code");
        },
        error: function () {
            el.tooltipster("content", "失败了");
        }
    });
}

function setupFinishLogin() {
    const el = $("#btnSetupFinishLogin");
    el.tooltipster("content", "登录中...");
    const code = ($("#setupLoginCode").val() || "").trim();
    if (!setupSessionId || code === "") {
        el.tooltipster("content", "缺少 session 或 code");
        return;
    }
    $.ajax({
        type: "POST",
        url: "api/picsive/sys/setup/login_finish/",
        data: { session_id: setupSessionId, code: code },
        success: function (rep) {
            rep = jQuery.parseJSON(JSON.stringify(rep));
            if (!rep.code) {
                el.tooltipster("content", rep.msg || "失败了");
                return;
            }
            setupSessionId = null;
            $("#setupLoginCode").val("");
            el.tooltipster("content", "登录成功");
            setupRefreshState();
        },
        error: function () {
            el.tooltipster("content", "失败了");
        }
    });
}

function setupLogout() {
    const el = $("#btnSetupLogout");
    el.tooltipster("content", "处理中...");
    $.ajax({
        type: "POST",
        url: "api/picsive/sys/setup/token_clear/",
        success: function (rep) {
            rep = jQuery.parseJSON(JSON.stringify(rep));
            if (!rep.code) throw Error();
            el.tooltipster("content", "已退出登录");
            setupRefreshState();
        },
        error: function () {
            el.tooltipster("content", "失败了");
        }
    });
}

function cfgLoad() {
    $("#cfgHint").html("");
    $.ajax({
        type: "GET",
        url: "api/picsive/sys/config/get/",
        success: function (rep) {
            rep = jQuery.parseJSON(JSON.stringify(rep));
            if (!rep.code) throw Error();
            const merged = rep.msg.merged;
            $("#cfgSysProxy").val((merged.sys && merged.sys.proxy) ? merged.sys.proxy : "");
            $("#cfgSaveURI").val((merged.biu && merged.biu.download && merged.biu.download.saveURI) ? merged.biu.download.saveURI : "");
            $("#cfgHint").html(`读取成功：${rep.msg.custom_path}`);
        },
        error: function () {
            $("#cfgHint").html("读取失败");
        }
    });
}

function cfgSave() {
    $("#cfgHint").html("");
    const updates = {
        "sys.proxy": ($("#cfgSysProxy").val() || "").trim(),
        "biu.download.saveURI": ($("#cfgSaveURI").val() || "").trim(),
    };
    $.ajax({
        type: "POST",
        url: "api/picsive/sys/config/set/",
        data: { data: JSON.stringify(updates) },
        success: function (rep) {
            rep = jQuery.parseJSON(JSON.stringify(rep));
            if (!rep.code) {
                $("#cfgHint").html(typeof rep.msg === "string" ? rep.msg : "保存失败");
                return;
            }
            const need = (rep.msg.need_restart && rep.msg.need_restart.length > 0) ? `；部分配置需要重启：${rep.msg.need_restart.join(",")}` : "";
            $("#cfgHint").html(`保存成功：${rep.msg.custom_path}${need}`);
            setupRefreshState();
        },
        error: function () {
            $("#cfgHint").html("保存失败");
        }
    });
}
