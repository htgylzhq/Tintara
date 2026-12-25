import { makeColors } from './make-colors.js'

// 右侧文件和 diff 面板的背景跟随代码主题。只有 Claude 自带的这两个会露出本配色的底色。
const CODE_THEME = { light: 'claude-light', dark: 'claude-dark' }

export const PALETTES = {
  parchment: makeColors({
  codeTheme: CODE_THEME,
  "label": "羊皮纸 / Everforest Dark",
  "id": "parchment",
  "light": {
    "gray": {
      "anchors": {
        "surface-0": "#f4ecd8",
        "surface-1": "#f5edda",
        "surface-2": "#f5eedd",
        "surface-3": "#f5eedd",
        "text-primary": "#50483B",
        "text-secondary": "#5d5548",
        "text-muted": "#6a6254"
      }
    },
    "roles": {
      "accent": "#8B5E3C",
      "warning": "#926015"
    }
  },
  "dark": {
    "gray": {
      "anchors": {
        "surface-0": "#2d353b",
        "surface-1": "#30383e",
        "surface-2": "#343b41",
        "surface-3": "#373f44",
        "text-primary": "#D3C6AA",
        "text-secondary": "#c6baa1",
        "text-muted": "#b8af98"
      }
    },
    "roles": {
      "accent": "#A7C080",
      "warning": {
        "seed": "#926015",
        "fillShade": 500
      }
    }
  }
}),
  sage: makeColors({
  codeTheme: CODE_THEME,
  "label": "豆沙绿 / Nord",
  "id": "sage",
  "light": {
    "gray": {
      "anchors": {
        "surface-0": "#cce8cf",
        "surface-1": "#cfe9d2",
        "surface-2": "#d2ebd5",
        "surface-3": "#d2ebd5",
        "text-primary": "#304535",
        "text-secondary": "#3c5241",
        "text-muted": "#495f4e"
      }
    },
    "roles": {
      "accent": "#23634D",
      "warning": "#926015"
    }
  },
  "dark": {
    "gray": {
      "anchors": {
        "surface-0": "#2e3440",
        "surface-1": "#313743",
        "surface-2": "#353a46",
        "surface-3": "#383e49",
        "text-primary": "#D8DEE9",
        "text-secondary": "#cad0db",
        "text-muted": "#bdc3ce"
      }
    },
    "roles": {
      "accent": "#88C0D0",
      "warning": "#926015"
    }
  }
}),
  solar: makeColors({
  codeTheme: CODE_THEME,
  "label": "Solarized Light / Gruvbox Dark",
  "id": "solar",
  "light": {
    "gray": {
      "anchors": {
        "surface-0": "#fdf6e3",
        "surface-1": "#fdf7e5",
        "surface-2": "#fdf7e6",
        "surface-3": "#fdf7e6",
        "text-primary": "#586E75",
        "text-secondary": "#586e75",
        "text-muted": "#586e75"
      }
    },
    "roles": {
      "accent": "#196BA2",
      "warning": "#926015"
    }
  },
  "dark": {
    "gray": {
      "anchors": {
        "surface-0": "#282828",
        "surface-1": "#2b2b2b",
        "surface-2": "#2f2f2f",
        "surface-3": "#323232",
        "text-primary": "#EBDBB2",
        "text-secondary": "#dbcda7",
        "text-muted": "#ccbe9c"
      }
    },
    "roles": {
      "accent": "#FABD2F",
      "warning": "#926015"
    }
  }
}),
  latte: makeColors({
  codeTheme: CODE_THEME,
  "label": "Catppuccin Latte / Tokyo Night",
  "id": "latte",
  "light": {
    "gray": {
      "anchors": {
        "surface-0": "#eff1f5",
        "surface-1": "#f0f2f6",
        "surface-2": "#f1f3f6",
        "surface-3": "#f1f3f6",
        "text-primary": "#4C4F69",
        "text-secondary": "#595c74",
        "text-muted": "#66697f"
      }
    },
    "roles": {
      "accent": "#783BC1",
      "warning": "#926015"
    }
  },
  "dark": {
    "gray": {
      "anchors": {
        "surface-0": "#1a1b26",
        "surface-1": "#1e1f29",
        "surface-2": "#21222d",
        "surface-3": "#252630",
        "text-primary": "#C0CAF5",
        "text-secondary": "#b3bce4",
        "text-muted": "#a5aed4"
      }
    },
    "roles": {
      "accent": "#7AA2F7",
      "warning": "#926015"
    }
  }
}),
}

export type PaletteName = keyof typeof PALETTES

export const isPaletteName = (value: unknown): value is PaletteName =>
  typeof value === 'string' && Object.hasOwn(PALETTES, value)
