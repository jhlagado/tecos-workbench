import { Route, Router, Switch } from "wouter";
import { useHashLocation } from "wouter/use-hash-location";

import { Shell } from "@/shell/Shell";
import { CardPage } from "@/pages/CardPage";
import { CardsPage } from "@/pages/CardsPage";
import { EmulatorPage } from "@/pages/EmulatorPage";
import { NotFound } from "@/pages/NotFound";

// Three pages, each at its own hash route: Cards (the front page), one Card,
// and the Emulator.
export function App() {
  return (
    <Router hook={useHashLocation}>
      <Shell>
        <Switch>
          <Route path="/">
            <CardsPage />
          </Route>
          <Route path="/cards/:id">{(params) => <CardPage id={decodeURIComponent(params.id)} />}</Route>
          <Route path="/emulator">
            <EmulatorPage />
          </Route>
          <Route>
            <NotFound />
          </Route>
        </Switch>
      </Shell>
    </Router>
  );
}
