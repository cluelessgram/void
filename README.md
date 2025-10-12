# Price & Image Flipper - Chrome Extension

A simple yet powerful Chrome extension that automatically swaps the positions of prices and product images on e-commerce product listing pages.

## Features

- 🔄 **Automatic Detection**: Smart algorithm detects product listings across various e-commerce platforms
- 🎯 **Flexible Selectors**: Works on Amazon, eBay, Shopify stores, and most custom e-commerce sites
- ⚡ **Lightweight**: Minimal performance impact with efficient DOM manipulation
- 🎛️ **Easy Control**: Simple toggle to enable/disable the flipping functionality
- 🔄 **Live Updates**: Watches for dynamically loaded content

## How to Install

### Development Mode

1. Clone this repository
2. Run `npm install` to install dependencies
3. Run `npm run build` to build the extension
4. Open Chrome and navigate to `chrome://extensions/`
5. Enable "Developer mode" in the top right
6. Click "Load unpacked" and select the `dist` folder from this project

### Using the Extension

1. Click the extension icon in your Chrome toolbar
2. Toggle the "Auto-Flip" switch to enable or disable
3. Visit any e-commerce product listing page
4. Prices and images will be automatically swapped!
5. Refresh the page after toggling for changes to take effect

## Compatible Websites

The extension works with most e-commerce platforms including:
- Amazon
- eBay
- Shopify stores
- WooCommerce stores
- Custom e-commerce sites

## Technical Details

- Built with React + TypeScript
- Uses Vite for fast builds
- Content script for DOM manipulation
- Chrome Storage API for settings persistence
- Flexible CSS selector-based detection

## Development

```sh
# Install dependencies
npm install

# Run development server (for popup UI)
npm run dev

# Build for production
npm run build
```

## Project Structure

```
├── public/
│   ├── manifest.json       # Chrome extension manifest
│   ├── content.js          # Content script for page manipulation
│   └── icons/              # Extension icons
├── src/
│   ├── pages/Index.tsx     # Popup UI
│   └── components/         # UI components
└── vite.config.ts          # Vite configuration
```

## How It Works

The extension uses a content script that:

1. Scans the page for common product container elements
2. Identifies price elements using currency symbols and patterns
3. Locates product images within the same containers
4. Swaps their positions using flexible CSS manipulation (flexbox order, grid positioning, or DOM reordering)
5. Watches for dynamically loaded content to handle infinite scroll and AJAX updates

## License

MIT License - feel free to use and modify as needed!
