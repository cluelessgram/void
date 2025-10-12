# Installation Guide

## Step-by-Step Installation

### 1. Build the Extension

```bash
npm install
npm run build
```

This creates a `dist` folder with all the extension files.

### 2. Load in Chrome

1. Open Google Chrome
2. Go to `chrome://extensions/` (paste this in the address bar)
3. Enable **Developer mode** using the toggle in the top-right corner
4. Click **Load unpacked**
5. Navigate to and select the `dist` folder from this project
6. The extension icon should now appear in your Chrome toolbar!

### 3. Using the Extension

1. **Click the extension icon** to open the popup
2. **Toggle "Auto-Flip"** to enable the feature (enabled by default)
3. **Visit any e-commerce site** with product listings
4. **Refresh the page** to see the changes
5. Prices and images will be automatically swapped!

## Testing It Out

Try visiting these popular sites to see the extension in action:
- Amazon product search results
- eBay listing pages
- Any Shopify store's collection pages
- Etsy search results

## Troubleshooting

**Extension not working?**
- Make sure the toggle is ON in the popup
- Refresh the page after enabling
- Check that you're on a product listing page (not a single product page)

**Images not swapping?**
- Some sites use custom layouts that may not be detected
- The extension works best on standard e-commerce layouts
- Try toggling off and on, then refreshing

**Can't find the extension?**
- Look for the purple/blue circular arrow icon in your Chrome toolbar
- You may need to click the puzzle piece icon and pin the extension

## Updating the Extension

When you make changes to the code:
1. Run `npm run build` again
2. Go to `chrome://extensions/`
3. Click the refresh icon on the extension card
4. Your changes are now live!
