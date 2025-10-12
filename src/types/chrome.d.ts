// Chrome Extension API type definitions
declare namespace chrome {
  namespace storage {
    interface StorageChange {
      oldValue?: any;
      newValue?: any;
    }

    interface StorageArea {
      get(keys: string[], callback: (items: { [key: string]: any }) => void): void;
      set(items: { [key: string]: any }, callback?: () => void): void;
    }

    const sync: StorageArea;
    const onChanged: {
      addListener(
        callback: (
          changes: { [key: string]: StorageChange },
          namespace: string
        ) => void
      ): void;
    };
  }
}
