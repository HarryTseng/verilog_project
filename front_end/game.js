(() => {
  const page = document.body.dataset.page;
  const cache = { playerId: localStorage.getItem("tug-player-id") };
  const ropePositions = new Map();

  async function post(url, payload) {
    const response = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });
    const result = await response.json();
    if (!response.ok) throw new Error(result.error || "請求失敗");
    return result;
  }

  function setText(id, value) {
    const element = document.getElementById(id);
    if (element) element.textContent = value;
  }

  function setError(id, message) {
    const element = document.getElementById(id);
    if (element) element.textContent = message || "";
  }

  function renderRope(id, position) {
    const marker = document.getElementById(id);
    const track = marker?.parentElement;
    if (!marker || !track) return;
    const travel = Math.max(0, track.clientWidth - marker.offsetWidth);
    const offset = (position / 200 - 0.5) * travel;
    marker.style.setProperty("--rope-offset", `${offset}px`);
  }

  function updateRope(id, position) {
    const boundedPosition = Math.max(0, Math.min(200, position));
    ropePositions.set(id, boundedPosition);
    renderRope(id, boundedPosition);
  }

  window.addEventListener("resize", () => {
    ropePositions.forEach((position, id) => renderRope(id, position));
  });

  function updatePlayer(snapshot) {
    const game = snapshot.game;
    const player = Object.values(snapshot.teams)
      .flatMap((team) => team.players)
      .find((entry) => entry.id === cache.playerId);
    if (!player) {
      localStorage.removeItem("tug-player-id");
      cache.playerId = null;
      document.getElementById("join-panel").classList.remove("hidden");
      document.getElementById("play-panel").classList.add("hidden");
      return;
    }

    document.getElementById("join-panel").classList.add("hidden");
    document.getElementById("play-panel").classList.remove("hidden");
    setText("player-name", player.nickname);
    const teamBadge = document.getElementById("player-team");
    teamBadge.textContent = snapshot.teams[player.team].name;
    teamBadge.className = `team-badge ${player.team}-badge`;
    setText("player-state", game.state_label);
    setText("player-time", game.state === 0 ? 60 : game.remaining_time);
    setText("player-clicks", player.clicks);
    setText("player-violations", player.violations);
    updateRope("player-rope-marker", game.position);
    setText("player-position", `${game.position < 100 ? "偏紅隊" : game.position > 100 ? "偏藍隊" : "中央"} · ${game.position}`);
    document.body.dataset.state = game.state_name.toLowerCase();

    const active = [1, 2, 3].includes(game.state);
    const button = document.getElementById("click-button");
    button.disabled = !active;
    button.className = `button tug-button ${player.team}-button${game.state === 3 ? " freeze-button" : ""}`;
    setText("click-label", game.state === 3 ? "仍要出力？" : active ? "點擊拔河" : "準備拔河");
    const hint = document.getElementById("player-hint");
    hint.className = "muted";
    if (game.state === 3) {
      hint.textContent = `紅燈！點擊會讓繩子往反方向移動，還有 ${game.event_time} 秒。`;
      hint.classList.add("event-hint", "event-freeze");
    } else if (game.state === 2) {
      hint.textContent = `雙倍力量！每次點擊力量加倍，還有 ${game.event_time} 秒。`;
      hint.classList.add("event-hint", "event-frenzy");
    } else if (game.state === 4) {
      hint.textContent = game.winner_label;
    } else {
      hint.textContent = active ? "現在點擊，幫隊伍把繩子拉向終點！" : "等待主持人開始遊戲。";
    }
  }

  function renderRoster(team, elementId) {
    const list = document.getElementById(elementId);
    if (!list) return;
    list.replaceChildren();
    for (const player of team.players) {
      const item = document.createElement("li");
      const name = document.createElement("span");
      const clicks = document.createElement("small");
      name.textContent = player.nickname;
      clicks.textContent = `${player.clicks} 次`;
      item.append(name, clicks);
      list.append(item);
    }
    if (team.players.length === 0) {
      const empty = document.createElement("li");
      empty.className = "empty-roster";
      empty.textContent = "等待隊員加入";
      list.append(empty);
    }
  }

  function updateDisplay(snapshot) {
    const { game, teams } = snapshot;
    setText("display-state", game.state_label);
    setText("display-time", game.state === 0 ? 60 : game.remaining_time);
    setText("red-clicks", teams.red.clicks);
    setText("blue-clicks", teams.blue.clicks);
    setText("red-count", teams.red.count);
    setText("blue-count", teams.blue.count);
    setText("player-count", `${teams.red.count + teams.blue.count} 人`);
    setText("red-violations", teams.red.violations);
    setText("blue-violations", teams.blue.violations);
    updateRope("display-rope-marker", game.position);
    renderRoster(teams.red, "red-players");
    renderRoster(teams.blue, "blue-players");

    const banner = document.querySelector("#winner-banner strong");
    if (banner) banner.textContent = game.state === 4 ? game.winner_label : `位置 ${game.position} / 200`;
    setText("display-position", game.position);
    document.body.dataset.state = game.state_name.toLowerCase();
    const eventLabel = document.getElementById("display-event");
    if (game.state === 2) {
      eventLabel.textContent = `雙倍力量！每次點擊力量加倍 · 剩餘 ${game.event_time} 秒`;
      eventLabel.className = "event-label is-active event-frenzy";
    } else if (game.state === 3) {
      eventLabel.textContent = `紅燈！點擊會讓繩子往反方向移動 · 剩餘 ${game.event_time} 秒`;
      eventLabel.className = "event-label is-active event-freeze";
    } else {
      eventLabel.textContent = "";
      eventLabel.className = "event-label";
    }
    setText("hardware-error", game.error ? `通訊狀態：${game.error}` : "");
    setText("mode-badge", game.simulation ? "模擬模式" : "FPGA 連線");

    const resultPanel = document.getElementById("result-panel");
    resultPanel.classList.toggle("hidden", game.state !== 4);
    setText("result-title", game.winner_label);
    setText(
      "mvp-label",
      game.mvp
        ? `本場 MVP：${game.mvp.nickname}（${teams[game.mvp.team].name}，${game.mvp.clicks} 次點擊）`
        : "本場尚無 MVP 資料",
    );
    document.getElementById("start-button").classList.toggle("hidden", game.state !== 0);
    document.getElementById("restart-button").classList.toggle("hidden", game.state !== 4);
  }

  function applySnapshot(snapshot) {
    if (page === "player") updatePlayer(snapshot);
    if (page === "display") updateDisplay(snapshot);
  }

  async function loadInitialState() {
    const response = await fetch("/api/state", { cache: "no-store" });
    if (!response.ok) throw new Error("無法讀取遊戲狀態");
    applySnapshot(await response.json());
  }

  function connectEvents() {
    const events = new EventSource("/api/events");
    events.onmessage = (event) => {
      applySnapshot(JSON.parse(event.data));
      const status = document.getElementById("connection-status");
      if (status) {
        const label = status.querySelector("span");
        if (label) label.textContent = "即時連線";
        status.classList.remove("is-reconnecting");
      }
    };
    events.onerror = () => {
      const status = document.getElementById("connection-status");
      if (status) {
        const label = status.querySelector("span");
        if (label) label.textContent = "重新連線中";
        status.classList.add("is-reconnecting");
      }
    };
  }

  function setupPlayer() {
    document.getElementById("join-form").addEventListener("submit", async (event) => {
      event.preventDefault();
      setError("join-error", "");
      const nickname = document.getElementById("nickname").value;
      try {
        const joined = await post("/api/join", { nickname });
        cache.playerId = joined.player_id;
        localStorage.setItem("tug-player-id", joined.player_id);
        setText("player-name", joined.nickname);
        await loadInitialState();
      } catch (error) {
        setError("join-error", error.message);
      }
    });

    document.getElementById("click-button").addEventListener("click", async () => {
      if (!cache.playerId) return;
      setError("player-error", "");
      try {
        await post("/api/click", { player_id: cache.playerId });
      } catch (error) {
        setError("player-error", error.message);
      }
    });
  }

  function setupDisplay() {
    document.getElementById("start-button").addEventListener("click", async () => {
      try {
        await post("/api/start", {});
      } catch (error) {
        setText("hardware-error", error.message);
      }
    });
    document.getElementById("restart-button").addEventListener("click", async () => {
      try {
        await post("/api/restart", {});
      } catch (error) {
        setText("hardware-error", error.message);
      }
    });
    fetch("/api/config")
      .then((response) => response.json())
      .then((config) => {
        const link = document.getElementById("join-url");
        link.href = config.join_url;
        link.textContent = config.join_url;
        setText("mode-badge", config.simulation ? "模擬模式" : "FPGA 連線");
      })
      .catch(() => setText("join-url", "無法取得加入網址"));
  }

  if (page === "player") setupPlayer();
  if (page === "display") setupDisplay();
  loadInitialState().catch((error) => {
    setError(page === "player" ? "join-error" : "hardware-error", error.message);
  });
  connectEvents();
})();
