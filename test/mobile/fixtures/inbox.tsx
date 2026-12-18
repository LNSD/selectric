import { Context, Effect, type Layer } from 'effect';
import { createContext, type ReactNode, useContext, useEffect, useState } from 'react';
import { Pressable, Text, View } from 'react-native';
import { greeting } from './greeting';

// A route used only by the screen tests: a stub of what a real screen does with a service, a control
// and a plain module.

export class Inbox extends Context.Service<
  Inbox,
  { readonly unread: Effect.Effect<ReadonlyArray<string>> }
>()('Inbox') {}

const InboxLayer = createContext<Layer.Layer<Inbox> | null>(null);

export const InboxProvider = ({
  layer,
  children,
}: {
  readonly layer: Layer.Layer<Inbox>;
  readonly children: ReactNode;
}) => <InboxLayer.Provider value={layer}>{children}</InboxLayer.Provider>;

export default function InboxScreen() {
  const layer = useContext(InboxLayer);
  const [unread, setUnread] = useState<ReadonlyArray<string> | null>(null);

  useEffect(() => {
    if (layer === null) return;
    const load = Effect.gen(function* () {
      const inbox = yield* Inbox;
      return yield* inbox.unread;
    });
    void Effect.runPromise(load.pipe(Effect.provide(layer))).then(setUnread);
  }, [layer]);

  return (
    <View>
      <Text role="heading">{greeting()}</Text>
      {unread === null ? (
        <Text>Loading</Text>
      ) : (
        <Text>{unread.length === 0 ? 'All read' : `${unread.length} unread`}</Text>
      )}
      <Pressable
        role="button"
        disabled={unread === null || unread.length === 0}
        onPress={() => setUnread([])}
      >
        <Text>Mark all read</Text>
      </Pressable>
    </View>
  );
}
