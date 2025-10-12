// Content script for Price & Image Flipper Chrome Extension
// This script runs on all web pages and swaps price/image positions

(function() {
  'use strict';

  let isEnabled = true;
  let hasFlipped = false;

  // Check if extension is enabled
  chrome.storage.sync.get(['enabled'], function(result) {
    isEnabled = result.enabled !== false; // Default to true
    if (isEnabled && !hasFlipped) {
      flipElements();
    }
  });

  // Listen for enable/disable messages
  chrome.storage.onChanged.addListener(function(changes, namespace) {
    if (changes.enabled) {
      isEnabled = changes.enabled.newValue;
      if (isEnabled && !hasFlipped) {
        flipElements();
      } else if (!isEnabled && hasFlipped) {
        // Reload page to restore original layout
        location.reload();
      }
    }
  });

  function flipElements() {
    // Common selectors for product containers
    const productSelectors = [
      'article',
      '[class*="product"]',
      '[class*="item"]',
      '[class*="card"]',
      '[data-testid*="product"]',
      '[data-cy*="product"]',
      '.product-item',
      '.product-card',
      '.item-card',
      '.grid-item',
      '[itemtype*="Product"]'
    ];

    // Common selectors for prices
    const priceSelectors = [
      '[class*="price"]',
      '[data-testid*="price"]',
      '[class*="cost"]',
      '[class*="amount"]',
      '.price',
      '.product-price',
      '.item-price',
      '[itemprop="price"]',
      '[itemprop="offers"]'
    ];

    // Common selectors for images
    const imageSelectors = [
      'img[class*="product"]',
      'img[class*="item"]',
      'img[alt*="product"]',
      '[class*="image-container"]',
      '[class*="img-wrapper"]',
      '[class*="product-image"]',
      'picture',
      '[itemprop="image"]'
    ];

    // Find all potential product containers
    const containers = [];
    productSelectors.forEach(selector => {
      try {
        const elements = document.querySelectorAll(selector);
        elements.forEach(el => {
          // Only add if it looks like a product card (has both image and price indicators)
          if (el.querySelector('img') && hasTextWithCurrency(el)) {
            containers.push(el);
          }
        });
      } catch (e) {
        // Skip invalid selectors
      }
    });

    // Process each container
    let flippedCount = 0;
    containers.forEach(container => {
      // Find image element
      let imageElement = null;
      for (const selector of imageSelectors) {
        const found = container.querySelector(selector);
        if (found) {
          imageElement = found.tagName === 'IMG' ? found.parentElement : found;
          break;
        }
      }
      if (!imageElement && container.querySelector('img')) {
        imageElement = container.querySelector('img').parentElement;
      }

      // Find price element
      let priceElement = null;
      for (const selector of priceSelectors) {
        const found = container.querySelector(selector);
        if (found && hasTextWithCurrency(found)) {
          priceElement = found;
          break;
        }
      }

      // If both found and they're siblings or have a common parent, swap them
      if (imageElement && priceElement && imageElement !== priceElement) {
        const parent = findCommonParent(imageElement, priceElement);
        if (parent && parent === container) {
          swapElements(imageElement, priceElement);
          flippedCount++;
        }
      }
    });

    if (flippedCount > 0) {
      hasFlipped = true;
      console.log(`Price & Image Flipper: Flipped ${flippedCount} product listings`);
    }
  }

  function hasTextWithCurrency(element) {
    const text = element.textContent || '';
    // Check for common currency symbols and price patterns
    return /[\$€£¥₹]|USD|EUR|GBP|\d+[.,]\d{2}/.test(text);
  }

  function findCommonParent(el1, el2) {
    const parents1 = [];
    let current = el1;
    while (current) {
      parents1.push(current);
      current = current.parentElement;
    }

    current = el2;
    while (current) {
      if (parents1.includes(current)) {
        return current;
      }
      current = current.parentElement;
    }
    return null;
  }

  function swapElements(el1, el2) {
    // Store original styles
    const el1OriginalOrder = window.getComputedStyle(el1).order;
    const el2OriginalOrder = window.getComputedStyle(el2).order;
    
    // Get the parent and their positions
    const parent = el1.parentElement;
    if (parent !== el2.parentElement) return;

    // Check if parent uses flexbox or grid
    const parentDisplay = window.getComputedStyle(parent).display;
    
    if (parentDisplay.includes('flex')) {
      // Use flexbox order
      const order1 = el1OriginalOrder !== 'auto' ? parseInt(el1OriginalOrder) : 0;
      const order2 = el2OriginalOrder !== 'auto' ? parseInt(el2OriginalOrder) : 0;
      
      el1.style.order = order2;
      el2.style.order = order1;
    } else if (parentDisplay.includes('grid')) {
      // Use grid positioning if possible
      const el1GridRow = window.getComputedStyle(el1).gridRowStart;
      const el2GridRow = window.getComputedStyle(el2).gridRowStart;
      
      if (el1GridRow !== 'auto' && el2GridRow !== 'auto') {
        el1.style.gridRowStart = el2GridRow;
        el2.style.gridRowStart = el1GridRow;
      }
    } else {
      // DOM swap for regular flow
      const el1Next = el1.nextSibling;
      const el2Next = el2.nextSibling;
      const el2Parent = el2.parentNode;
      const el1Parent = el1.parentNode;

      if (el1Next === el2) {
        el1Parent.insertBefore(el2, el1);
      } else if (el2Next === el1) {
        el2Parent.insertBefore(el1, el2);
      } else {
        el1Parent.insertBefore(el2, el1Next);
        el2Parent.insertBefore(el1, el2Next);
      }
    }
  }

  // Run on page load
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', () => {
      if (isEnabled) setTimeout(flipElements, 1000);
    });
  } else {
    if (isEnabled) setTimeout(flipElements, 1000);
  }

  // Watch for dynamic content
  const observer = new MutationObserver(() => {
    if (isEnabled && !hasFlipped) {
      flipElements();
    }
  });

  observer.observe(document.body, {
    childList: true,
    subtree: true
  });
})();
