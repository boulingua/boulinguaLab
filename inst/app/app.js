(() => {
  const one = s => document.querySelector(s);
  let timer, popup, recorder, micButton, recordingTimer, nav = false;
  const strings = () => JSON.parse(one("#screen").dataset.messages);
  const codes = ["de", "fr", "en"];
  let restore = null;
  let revision = 0, pending = false;
  function notice(text) {
    clearTimeout(popup);
    one("#notice").textContent = text;
    popup = setTimeout(() => { one("#notice").textContent = ""; }, 6000);
  }
  function send(action, value = "", extra = {}) {
    const screen = one("#screen");
    if (!screen) return;
    if (recorder && action !== "save") {
      one("#interface").value = codes.indexOf(screen.lang) + 1;
      one("#lang").value = screen.dataset.lang;
      return notice(strings().stopFirst);
    }
    if (action === "interface") {
      restore = {open:[...document.querySelectorAll("main details")].map(el => el.open),
                 focus:document.activeElement?.id === "interface", y:window.scrollY};
      notice("");
    }
    clearTimeout(timer);
    const answers = {}, spoken = {};
    document.querySelectorAll("[data-field]").forEach(el => {
      answers[el.dataset.field] = el.type === "checkbox" ? (el.checked ? "ja" : "") : el.value;
      spoken[el.dataset.field] = el.dataset.spoken === "1";
    });
    if (action === "pull" && !confirm(value + " · " + strings().confirm)) return;
    nav = ["unit", "phase", "priority", "course", "language", "view"].includes(action);
    if (nav) notice("");
    Shiny.setInputValue("event", {action, value, answers, spoken, revision, version: screen.dataset.version,
      rating: one("#rating")?.value || "", ...extra}, {priority: "event"});
  }
  function edit(el) {
    revision++;
    pending = true;
    const result = el.closest(".field")?.querySelector(".result");
    if (result) result.hidden = true;
    clearTimeout(timer);
    one("#saved").textContent = strings().saving;
    timer = setTimeout(() => send("save"), 400);
  }
  function pcm(samples) {
    const bytes = new ArrayBuffer(44 + samples.length * 2);
    const dv = new DataView(bytes);
    function word(offset, text) {
      for (let i = 0; i < text.length; i++) dv.setUint8(offset + i, text.charCodeAt(i));
    }
    word(0, "RIFF"); dv.setUint32(4, bytes.byteLength - 8, true); word(8, "WAVEfmt ");
    dv.setUint32(16, 16, true); dv.setUint16(20, 1, true); dv.setUint16(22, 1, true);
    dv.setUint32(24, 16000, true); dv.setUint32(28, 32000, true);
    dv.setUint16(32, 2, true); dv.setUint16(34, 16, true);
    word(36, "data"); dv.setUint32(40, samples.length * 2, true);
    let peak = 0;
    for (let i = 0; i < samples.length; i++) {
      peak = Math.max(peak, Math.abs(samples[i]));
      dv.setInt16(44 + 2 * i, Math.max(-1, Math.min(1, samples[i])) * 32767, true);
    }
    if (peak < .005) throw Error("silence");
    let raw = "";
    for (let i = 0; i < bytes.byteLength; i += 8192) {
      raw += String.fromCharCode(...new Uint8Array(bytes.slice(i, i + 8192)));
    }
    return btoa(raw);
  }
  async function microphone(btn) {
    if (recorder) {
      if (micButton === btn && recorder.state === "recording") recorder.stop();
      return;
    }
    if (!navigator.mediaDevices?.getUserMedia || !window.MediaRecorder) {
      return notice(strings().unsupported);
    }
    let stream;
    try {
      stream = await navigator.mediaDevices.getUserMedia({audio: true});
      if (!btn.isConnected || recorder) return stream.getTracks().forEach(t => t.stop());
      const clips = [];
      recorder = new MediaRecorder(stream);
      micButton = btn;
      const version = one("#screen").dataset.version;
      recorder.ondataavailable = ev => clips.push(ev.data);
      recorder.onstop = async () => {
        stream.getTracks().forEach(t => t.stop());
        clearTimeout(recordingTimer);
        btn.textContent = strings().speak;
        btn.classList.remove("live");
        recorder = null;
        try {
          const decoder = new OfflineAudioContext(1, 1, 16000);
          const decoded = await decoder.decodeAudioData(await new Blob(clips).arrayBuffer());
          const audio = pcm(decoded.getChannelData(0).subarray(0, 960000));
          if (one("#screen")?.dataset.version === version) send("speech", btn.dataset.mic, {audio});
        } catch { notice(strings().tryAgain); }
      };
      recorder.start();
      btn.textContent = strings().stop;
      btn.classList.add("live");
      recordingTimer = setTimeout(() => {
        if (recorder?.state === "recording") recorder.stop();
      }, 60000);
    } catch {
      stream?.getTracks().forEach(t => t.stop());
      recorder = null;
      notice(strings().mic);
    }
  }
  // Optional reading aid. Only use the selected local voice, never a default
  // or remote service. Learners' answers are outside the passage element.
  let reading = null;
  function localVoice(button) {
    if (!window.speechSynthesis || !window.SpeechSynthesisUtterance) return;
    const lang = button.previousElementSibling.lang;
    const preferred = {es:"es-es", pt:"pt-pt", zh:"zh-cn"}[lang];
    return speechSynthesis.getVoices().find(v => {
      const tag = v.lang.toLowerCase().replaceAll("_", "-");
      return v.localService === true &&
        (preferred ? tag === preferred : tag.split("-")[0] === lang);
    });
  }
  function stopReading() {
    if (!reading) return;
    const button = reading.button;
    reading = null;
    speechSynthesis.cancel();
    button.textContent = button.dataset.start;
  }
  function updateReader() {
    const button = one("#read-passage");
    if (reading && button !== reading.button) stopReading();
    if (!button) return;
    button.lang = one("#screen").lang;
    button.hidden = !localVoice(button);
    if (button.hidden) stopReading();
  }
  function readPassage(button) {
    if (reading) return stopReading();
    const voice = localVoice(button);
    if (!voice) return updateReader();
    const text = button.previousElementSibling.textContent.trim();
    const parts = text.match(/[^。！？.!?؟]+[。！？.!?؟]*/gu) || [text];
    function next() {
      if (!parts.length) {
        reading = null;
        button.textContent = button.dataset.start;
        return;
      }
      const sentence = new SpeechSynthesisUtterance(parts.shift().trim());
      sentence.voice = voice;
      sentence.lang = voice.lang;
      sentence.rate = 0.9;
      reading = {button, sentence};
      sentence.onend = () => { if (reading?.sentence === sentence) next(); };
      sentence.onerror = () => {
        if (reading?.sentence !== sentence) return;
        stopReading();
        notice(button.dataset.error);
      };
      try { speechSynthesis.speak(sentence); } catch { sentence.onerror(); }
    }
    button.textContent = button.dataset.stop;
    next();
  }
  window.speechSynthesis?.addEventListener("voiceschanged", updateReader);
  window.addEventListener("pagehide", stopReading);
  window.addEventListener("beforeunload", e => {
    if (!pending) return;
    e.preventDefault();
    e.returnValue = "";
  });
  document.addEventListener("input", e => {
    if (e.target.matches("[data-field]")) edit(e.target);
  });
  document.addEventListener("click", e => {
    const btn = e.target.closest("button");
    if (!btn) return;
    if (btn.id === "read-passage") return readPassage(btn);
    if (btn.dataset.locale) return send("interface", btn.dataset.locale);
    if (btn.id === "expand-art") return one("#art").showModal();
    if (btn.id === "close-art") return one("#art").close();
    if (btn.dataset.action) send(btn.dataset.action, btn.dataset.value);
    else if (btn.dataset.mic) microphone(btn);
  });
  document.addEventListener("change", e => {
    if (e.target.id === "interface") return send("interface", codes[e.target.valueAsNumber - 1]);
    if (e.target.dataset.change) send(e.target.dataset.change, e.target.value);
  });
  document.addEventListener("DOMContentLoaded", () => {
    document.documentElement.lang = "en";
    Shiny.addCustomMessageHandler("saved", message => {
      if (message.revision !== revision) return;
      pending = false;
      if (one("#saved")) one("#saved").textContent = strings().saved;
    });
    Shiny.addCustomMessageHandler("status", ({text, busy}) => {
      one("#busy").hidden = !busy;
      one("#page").inert = busy;
      if (busy) one("#busy span").textContent = text;
      else notice(text);
    });
    Shiny.addCustomMessageHandler("transcript", ({field, text}) => {
      const area = document.getElementById("a" + field);
      if (!area || area.value.length + text.length + 1 > area.maxLength) {
        return notice(strings().tooLong);
      }
      area.value = area.value ? area.value + " " + text : text;
      area.dataset.spoken = "1";
      area.closest(".field").querySelector(".transcript").textContent = strings().transcript;
      edit(area);
      area.focus();
    });
    new MutationObserver(() => {
      const screen = one("#screen");
      if (!screen) return;
      updateReader();
      document.documentElement.lang = screen.lang;
      one("#lab").lang = screen.lang;
      one("#busy button").textContent = strings().cancel;
      if (restore) {
        document.querySelectorAll("main details").forEach((el, i) => { el.open = Boolean(restore.open[i]); });
        if (restore.focus) one("#interface").focus({preventScroll:true});
        window.scrollTo(0, restore.y);
        restore = null;
      }
      if (nav) {
        window.scrollTo(0, 0);
        one("#content").focus({preventScroll: true});
        nav = false;
      }
      for (const selector of [".phases .active", ".units .current"]) {
        const node = one(selector);
        if (!node) continue;
        const parent = node.parentElement;
        if (parent.scrollWidth > parent.clientWidth) {
          parent.scrollLeft = Math.max(0, node.offsetLeft - parent.offsetLeft - 20);
        }
        if (parent.scrollHeight > parent.clientHeight) {
          parent.scrollTop = Math.max(0, node.offsetTop - parent.offsetTop - 60);
        }
      }
    }).observe(one("#page"), {childList:true});
  });
})();
