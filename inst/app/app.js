(() => {
  const one = s => document.querySelector(s);
  let timer, popup, recorder, micButton, recordingTimer, nav = false;
  let revision = 0, pending = false;
  function notice(text) {
    clearTimeout(popup);
    one("#notice").textContent = text;
    popup = setTimeout(() => { one("#notice").textContent = ""; }, 6000);
  }
  function send(action, value = "", extra = {}) {
    const screen = one("#screen");
    if (!screen) return;
    if (recorder && action !== "save") return notice("Bitte zuerst die Aufnahme stoppen.");
    clearTimeout(timer);
    const answers = {}, spoken = {};
    document.querySelectorAll("[data-field]").forEach(el => {
      answers[el.dataset.field] = el.type === "checkbox" ? (el.checked ? "ja" : "") : el.value;
      spoken[el.dataset.field] = el.dataset.spoken === "1";
    });
    if (action === "pull" && !confirm(value + " jetzt über Ollama aus dem Internet laden? Der Download kann mehrere GB groß sein.")) return;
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
    one("#saved").textContent = "Speichert …";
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
      return notice("Dieser Browser unterstützt keine lokale Mikrofonaufnahme.");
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
        btn.textContent = "Antwort sprechen";
        btn.classList.remove("live");
        recorder = null;
        try {
          const decoder = new OfflineAudioContext(1, 1, 16000);
          const decoded = await decoder.decodeAudioData(await new Blob(clips).arrayBuffer());
          const audio = pcm(decoded.getChannelData(0).subarray(0, 960000));
          if (one("#screen")?.dataset.version === version) send("speech", btn.dataset.mic, {audio});
        } catch { notice("Keine verwertbare Aufnahme. Bitte erneut sprechen."); }
      };
      recorder.start();
      btn.textContent = "Aufnahme stoppen";
      btn.classList.add("live");
      recordingTimer = setTimeout(() => {
        if (recorder?.state === "recording") recorder.stop();
      }, 60000);
    } catch {
      stream?.getTracks().forEach(t => t.stop());
      recorder = null;
      notice("Mikrofon nicht verfügbar. Bitte Browserfreigabe prüfen.");
    }
  }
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
    if (btn.id === "expand-art") return one("#art").showModal();
    if (btn.id === "close-art") return one("#art").close();
    if (btn.dataset.action) send(btn.dataset.action, btn.dataset.value);
    else if (btn.dataset.mic) microphone(btn);
  });
  document.addEventListener("change", e => {
    if (e.target.dataset.change) send(e.target.dataset.change, e.target.value);
  });
  document.addEventListener("DOMContentLoaded", () => {
    document.documentElement.lang = "de";
    Shiny.addCustomMessageHandler("saved", message => {
      if (message.revision !== revision) return;
      pending = false;
      if (one("#saved")) one("#saved").textContent = "Lokal gespeichert";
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
        return notice("Das Transkript passt nicht mehr ins Antwortfeld.");
      }
      area.value = area.value ? area.value + " " + text : text;
      area.dataset.spoken = "1";
      area.closest(".field").querySelector(".transcript").textContent = "Transkript vor der Abgabe prüfen.";
      edit(area);
      area.focus();
    });
    new MutationObserver(() => {
      const screen = one("#screen");
      if (!screen) return;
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
