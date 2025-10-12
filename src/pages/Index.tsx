import { useState, useEffect } from "react";
import { Switch } from "@/components/ui/switch";
import { Card } from "@/components/ui/card";
import { Repeat2, ShoppingBag, Info } from "lucide-react";

const Index = () => {
  const [isEnabled, setIsEnabled] = useState(true);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    // Load saved state
    if (typeof chrome !== 'undefined' && chrome?.storage) {
      chrome.storage.sync.get(['enabled'], function(result) {
        setIsEnabled(result.enabled !== false);
        setIsLoading(false);
      });
    } else {
      setIsLoading(false);
    }
  }, []);

  const handleToggle = (checked: boolean) => {
    setIsEnabled(checked);
    if (typeof chrome !== 'undefined' && chrome?.storage) {
      chrome.storage.sync.set({ enabled: checked });
    }
  };

  return (
    <div className="w-[320px] min-h-[400px] bg-background p-6">
      <div className="flex items-center gap-3 mb-6">
        <div className="p-2 bg-primary/10 rounded-lg">
          <Repeat2 className="h-6 w-6 text-primary" />
        </div>
        <div>
          <h1 className="text-xl font-bold text-foreground">Price & Image Flipper</h1>
          <p className="text-xs text-muted-foreground">Smart layout adjustment</p>
        </div>
      </div>

      <Card className="p-4 mb-4 bg-card border-border">
        <div className="flex items-center justify-between mb-3">
          <div className="flex items-center gap-2">
            <ShoppingBag className="h-5 w-5 text-primary" />
            <span className="font-medium text-foreground">Auto-Flip</span>
          </div>
          <Switch
            checked={isEnabled}
            onCheckedChange={handleToggle}
            disabled={isLoading}
          />
        </div>
        <p className="text-sm text-muted-foreground">
          {isEnabled 
            ? "Automatically swapping prices and images on product listings" 
            : "Extension is currently disabled"}
        </p>
      </Card>

      <div className="space-y-3">
        <div className="flex items-start gap-2 p-3 bg-muted/50 rounded-lg">
          <Info className="h-4 w-4 text-primary mt-0.5 flex-shrink-0" />
          <div className="text-xs text-muted-foreground">
            <p className="font-medium text-foreground mb-1">How it works</p>
            <p>This extension detects product listings on e-commerce sites and automatically swaps the positions of prices and product images.</p>
          </div>
        </div>

        <div className="text-xs text-muted-foreground space-y-1">
          <p className="font-medium text-foreground">Compatible with:</p>
          <ul className="list-disc list-inside space-y-0.5 ml-1">
            <li>Amazon, eBay, Shopify stores</li>
            <li>Most major e-commerce platforms</li>
            <li>Custom online stores</li>
          </ul>
        </div>
      </div>

      <div className="mt-6 pt-4 border-t border-border">
        <p className="text-xs text-center text-muted-foreground">
          Toggle off to disable. Refresh the page after toggling.
        </p>
      </div>
    </div>
  );
};

export default Index;
